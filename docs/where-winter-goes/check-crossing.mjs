// Run with Node. Use exactly the rules that ship inside the offline study.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { runInNewContext } from 'node:vm'

const file = new URL('./the-last-ferry.html', import.meta.url)
const html = readFileSync(file, 'utf8')
const rules = html.match(/<script id="rules">([\s\S]*?)<\/script>/)[1]
const { initial, ids, exchange, capacity, state, arrival } = runInNewContext(
  rules + '\n;({ initial, ids, exchange, capacity, state, arrival })'
)
const totalHeat = v => ids.reduce((sum, key) => sum + v[key], 0)
const initialHeat = totalHeat(initial())
const results = { paths: 0, onTime: 0, unharmed: 0, maximum: 0, maximumUnharmed: 0 }
const states = new Set()

// Count complete three-beat paths, including equivalent positions reached by
// different histories. This excludes sending Nell early and undoing an action.
function visit(v, remaining, biggestOnly) {
  assert.equal(totalHeat(v), initialHeat)
  if (!remaining) {
    states.add(JSON.stringify(v))
    const { route, bread, light } = state(v)
    const clean = Boolean(route && bread && light)
    results.paths++
    if (route) results.onTime++
    if (clean) results.unharmed++
    if (biggestOnly) {
      results.maximum++
      if (clean) results.maximumUnharmed++
    }
    assert.ok(arrival(v).report)
    return
  }
  for (const a of ids) for (const b of ids) {
    const max = capacity(v, a, b)
    assert.throws(() => exchange(v, a, b, max + 1))
    assert.throws(() => exchange(v, a, b, 0))
    for (let amount = 1; amount <= max; amount++) {
      const next = exchange(v, a, b, amount)
      assert.ok(next[a] >= next[b])
      assert.equal(next[a], v[a] - amount)
      assert.equal(next[b], v[b] + amount)
      visit(next, remaining - 1, biggestOnly && amount === max)
    }
  }
}

assert.equal(state(exchange(initial(), 'cut', 'wheel', 2)).route, 'walk')
const shared = ['oven', 'beacon', 'cut'].reduce((v, k) => exchange(v, k, 'wheel', 1), initial())
assert.ok(state(shared).route === 'sail' && state(shared).light && state(shared).bread)
assert.equal(state(exchange(initial(), 'oven', 'wheel', 3)).bread, false)
assert.equal(state(exchange(initial(), 'beacon', 'wheel', 3)).light, false)

visit(initial(), 3, true)
assert.ok(results.onTime < results.paths && results.unharmed < results.onTime)
assert.ok(results.maximumUnharmed < results.maximum)
console.log({ ...results, distinctEndStates: states.size })
