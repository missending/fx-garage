import { nui } from './messages'
import type { OpenPayload } from './messages'

const sample: OpenPayload = {
  garage: { id: 'legion', label: 'Legion Square', type: 'public' },
  canImpound: true,
  fee: 500,
  inVehicle: true,
  strings: {},
  vehicles: [
    {
      plate: 'FXG 0001',
      model: 'sultan',
      nickname: 'Daily',
      state: 'stored',
      garage: 'legion',
      fuel: 82,
      body: 91,
      engine: 100,
      type: 'car',
      fee: 0,
    },
    {
      plate: 'FXG 0002',
      model: 'bati',
      state: 'out',
      garage: 'legion',
      fuel: 40,
      body: 60,
      engine: 75,
      type: 'motorcycle',
      fee: 0,
    },
    {
      plate: 'FXG 0004',
      model: 'blista',
      state: 'impounded',
      garage: 'impound',
      fuel: 12,
      body: 35,
      engine: 50,
      type: 'car',
      fee: 500,
      impoundReason: 'Abandoned on the highway',
    },
  ],
}

export function startBrowserPreview() {
  document.body.classList.add('browser')
  nui.debug('garage:open', sample, 100)
  nui.debug('nk:notify', { message: 'Browser preview: data is mocked', type: 'info' }, 300)
  window.addEventListener('keydown', (event) => {
    if (event.key === 'F2') nui.debug('garage:open', sample)
    if (event.key === 'F4')
      nui.debug('garage:progress', { label: 'Bringing out FXG 0001', duration: 2500 })
  })
}
