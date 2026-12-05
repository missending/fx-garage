import { createNui } from '@missending/nui-kit'
import type { NotifyOptions } from '@missending/nui-kit'

export type GarageType = 'public' | 'job' | 'impound'
export type VehicleState = 'stored' | 'out' | 'impounded'
export type Strings = Record<string, string>

export interface GarageInfo {
  id: string
  label: string
  type: GarageType
}

export interface VehicleInfo {
  plate: string
  model: string
  nickname?: string | null
  state: VehicleState
  garage?: string | null
  fuel: number
  body: number
  engine: number
  type: string
  fee: number
  impoundReason?: string | null
}

export interface OpenPayload {
  garage: GarageInfo
  vehicles: VehicleInfo[]
  canImpound: boolean
  fee: number
  inVehicle: boolean
  strings: Strings
}

export interface UpdatePayload {
  vehicles: VehicleInfo[]
  canImpound: boolean
  inVehicle: boolean
}

export interface ActionResult {
  ok: boolean
  error?: string
  message?: string
  fee?: number
  plate?: string
  nickname?: string | null
  target?: string
  owned?: boolean
}

export type Messages = {
  'garage:open': OpenPayload
  'garage:update': UpdatePayload
  'garage:close': unknown
  'garage:progress': { label: string; duration: number }
  'nk:notify': NotifyOptions
}

export type Callbacks = {
  close: { req: Record<string, never>; res: ActionResult }
  retrieve: { req: { plate: string }; res: ActionResult }
  store: { req: Record<string, never>; res: ActionResult }
  rename: { req: { plate: string; nickname: string }; res: ActionResult }
  transfer: { req: { plate: string; target: number }; res: ActionResult }
  impound: { req: { reason: string }; res: ActionResult }
}

export const nui = createNui<Messages, Callbacks>()
