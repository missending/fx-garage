import { describe, expect, it } from 'vitest'
import { buildMenu, condition, displayName, money, parseAction, stateLabel, t } from './format'
import type { GarageInfo, VehicleInfo } from './messages'

const garage: GarageInfo = { id: 'legion', label: 'Legion Square', type: 'public' }

function vehicle(overrides: Partial<VehicleInfo> = {}): VehicleInfo {
  return {
    plate: 'AAA 111',
    model: 'sultan',
    state: 'stored',
    fuel: 80.4,
    body: 85,
    engine: 99.6,
    type: 'car',
    fee: 0,
    ...overrides,
  }
}

describe('t', () => {
  it('prefers server strings, then defaults, then the key', () => {
    expect(t({ retrieve: 'Sortir' }, 'retrieve')).toBe('Sortir')
    expect(t({}, 'retrieve')).toBe('Take out')
    expect(t({}, 'unknown_key')).toBe('unknown_key')
  })

  it('interpolates placeholders', () => {
    expect(t({}, 'release', { fee: '$500' })).toBe('Release for $500')
    expect(t({ hi: '{a} and {a} and {b}' }, 'hi', { a: 1, b: 'x' })).toBe('1 and 1 and x')
  })
})

describe('money', () => {
  it('groups thousands', () => {
    expect(money(500)).toBe('$500')
    expect(money(12500)).toBe('$12,500')
    expect(money(1234567.8)).toBe('$1,234,568')
    expect(money(-20)).toBe('-$20')
  })
})

describe('labels', () => {
  it('uses the nickname when present', () => {
    expect(displayName(vehicle())).toBe('Sultan')
    expect(displayName(vehicle({ nickname: 'Daily' }))).toBe('Daily')
    expect(displayName(vehicle({ nickname: '   ' }))).toBe('Sultan')
  })

  it('shows the fee for impounded vehicles and the state otherwise', () => {
    expect(stateLabel(vehicle(), {})).toBe('Stored')
    expect(stateLabel(vehicle({ state: 'out' }), {})).toBe('Out')
    expect(stateLabel(vehicle({ state: 'impounded', fee: 500 }), {})).toBe('$500')
  })

  it('rounds condition values', () => {
    expect(condition(vehicle(), {})).toBe('Fuel 80% / Body 85% / Engine 100%')
  })
})

describe('parseAction', () => {
  it('splits action ids and keeps plates with colons intact', () => {
    expect(parseAction('store')).toEqual({ action: 'store' })
    expect(parseAction('act:retrieve:AAA 111')).toEqual({ action: 'retrieve', plate: 'AAA 111' })
    expect(parseAction('act:rename:A:B')).toEqual({ action: 'rename', plate: 'A:B' })
  })
})

describe('buildMenu', () => {
  it('adds store and impound entries based on context', () => {
    const base = { garage, vehicles: [], strings: {}, canImpound: false, inVehicle: false }
    expect(buildMenu(base)).toEqual([])
    expect(buildMenu({ ...base, inVehicle: true }).map((i) => i.id)).toEqual(['store'])
    expect(buildMenu({ ...base, inVehicle: true, canImpound: true }).map((i) => i.id)).toEqual([
      'store',
      'impound',
    ])
    const impound: GarageInfo = { id: 'impound', label: 'Lot', type: 'impound' }
    expect(buildMenu({ ...base, garage: impound, inVehicle: true })).toEqual([])
  })

  it('builds vehicle entries with action submenus', () => {
    const items = buildMenu({
      garage,
      strings: {},
      canImpound: false,
      inVehicle: false,
      vehicles: [vehicle(), vehicle({ plate: 'BBB 222', model: 'bati', state: 'out' })],
    })
    expect(items).toHaveLength(2)
    expect(items[0]?.id).toBe('veh:AAA 111')
    expect(items[0]?.label).toBe('Sultan')
    expect(items[0]?.description).toBe('AAA 111 - Sultan')
    expect(items[0]?.rightLabel).toBe('Stored')
    expect(items[0]?.children?.map((c) => c.id)).toEqual([
      'act:retrieve:AAA 111',
      'act:rename:AAA 111',
      'act:transfer:AAA 111',
    ])
    expect(items[1]?.disabled).toBe(true)
    expect(items[1]?.children?.[0]?.disabled).toBe(true)
    expect(items[1]?.children?.[2]?.disabled).toBe(true)
    expect(items[1]?.children?.[1]?.disabled).toBeUndefined()
  })

  it('only offers release for impounded vehicles', () => {
    const items = buildMenu({
      garage: { id: 'impound', label: 'Lot', type: 'impound' },
      strings: {},
      canImpound: false,
      inVehicle: false,
      vehicles: [vehicle({ state: 'impounded', fee: 750, impoundReason: 'Speeding' })],
    })
    expect(items[0]?.rightLabel).toBe('$750')
    expect(items[0]?.children).toHaveLength(1)
    expect(items[0]?.children?.[0]?.label).toBe('Release for $750')
    expect(items[0]?.children?.[0]?.description).toBe('Speeding')
  })
})
