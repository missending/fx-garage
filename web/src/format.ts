import type { MenuItem } from '@missending/nui-kit'
import type { GarageInfo, Strings, VehicleInfo } from './messages'

const defaults: Strings = {
  public: 'Public garage',
  job: 'Job garage',
  impound: 'Impound lot',
  empty: 'No vehicles here',
  store_current: 'Store current vehicle',
  store_current_desc: 'Park the vehicle you are driving',
  impound_nearby: 'Impound nearby vehicle',
  impound_nearby_desc: 'Send the closest vehicle to the impound lot',
  retrieve: 'Take out',
  release: 'Release for {fee}',
  rename: 'Rename',
  rename_desc: 'Give this vehicle a nickname',
  transfer: 'Transfer',
  transfer_desc: 'Give this vehicle to another player',
  state_stored: 'Stored',
  state_out: 'Out',
  state_impounded: 'Impounded',
  fuel: 'Fuel',
  body: 'Body',
  engine: 'Engine',
  reason: 'Reason',
  nickname: 'Nickname',
  target: 'Server id of the new owner',
  confirm: 'Confirm',
  cancel: 'Cancel',
  retrieving: 'Bringing out {plate}',
}

export function t(strings: Strings, key: string, vars?: Record<string, string | number>): string {
  let text = strings[key] ?? defaults[key] ?? key
  if (vars) {
    for (const [name, value] of Object.entries(vars)) {
      text = text.split(`{${name}}`).join(String(value))
    }
  }
  return text
}

export function money(amount: number): string {
  const whole = Math.round(Math.abs(amount))
  const grouped = whole.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',')
  return `${amount < 0 ? '-' : ''}$${grouped}`
}

export function modelName(model: string): string {
  return model.charAt(0).toUpperCase() + model.slice(1)
}

export function displayName(vehicle: VehicleInfo): string {
  return vehicle.nickname && vehicle.nickname.trim() !== ''
    ? vehicle.nickname
    : modelName(vehicle.model)
}

export function stateLabel(vehicle: VehicleInfo, strings: Strings): string {
  if (vehicle.state === 'impounded') return money(vehicle.fee)
  return t(strings, `state_${vehicle.state}`)
}

export function condition(vehicle: VehicleInfo, strings: Strings): string {
  const fuel = `${t(strings, 'fuel')} ${Math.round(vehicle.fuel)}%`
  const body = `${t(strings, 'body')} ${Math.round(vehicle.body)}%`
  const engine = `${t(strings, 'engine')} ${Math.round(vehicle.engine)}%`
  return `${fuel} / ${body} / ${engine}`
}

export function parseAction(id: string): { action: string; plate?: string } {
  const [action = '', ...rest] = id.split(':')
  if (action !== 'act') return { action }
  const [name = '', ...plateParts] = rest
  return { action: name, plate: plateParts.join(':') }
}

export interface MenuOptions {
  garage: GarageInfo
  vehicles: VehicleInfo[]
  strings: Strings
  canImpound: boolean
  inVehicle: boolean
}

export function vehicleActions(vehicle: VehicleInfo, strings: Strings): MenuItem[] {
  const items: MenuItem[] = []
  if (vehicle.state === 'impounded') {
    items.push({
      id: `act:retrieve:${vehicle.plate}`,
      label: t(strings, 'release', { fee: money(vehicle.fee) }),
      description: vehicle.impoundReason ?? condition(vehicle, strings),
    })
    return items
  }
  items.push({
    id: `act:retrieve:${vehicle.plate}`,
    label: t(strings, 'retrieve'),
    description: condition(vehicle, strings),
    disabled: vehicle.state !== 'stored',
  })
  items.push({
    id: `act:rename:${vehicle.plate}`,
    label: t(strings, 'rename'),
    description: t(strings, 'rename_desc'),
  })
  items.push({
    id: `act:transfer:${vehicle.plate}`,
    label: t(strings, 'transfer'),
    description: t(strings, 'transfer_desc'),
    disabled: vehicle.state !== 'stored',
  })
  return items
}

export function buildMenu({
  garage,
  vehicles,
  strings,
  canImpound,
  inVehicle,
}: MenuOptions): MenuItem[] {
  const items: MenuItem[] = []
  if (inVehicle && garage.type !== 'impound') {
    items.push({
      id: 'store',
      label: t(strings, 'store_current'),
      description: t(strings, 'store_current_desc'),
    })
  }
  if (canImpound) {
    items.push({
      id: 'impound',
      label: t(strings, 'impound_nearby'),
      description: t(strings, 'impound_nearby_desc'),
    })
  }
  for (const vehicle of vehicles) {
    items.push({
      id: `veh:${vehicle.plate}`,
      label: displayName(vehicle),
      description: `${vehicle.plate} - ${modelName(vehicle.model)}`,
      rightLabel: stateLabel(vehicle, strings),
      disabled: vehicle.state === 'out',
      children: vehicleActions(vehicle, strings),
    })
  }
  return items
}
