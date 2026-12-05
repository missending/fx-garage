import { useCallback, useMemo, useState } from 'react'
import {
  InputDialog,
  Menu,
  NotificationStack,
  NuiProvider,
  ProgressBar,
  useNotifications,
  useProgress,
} from '@missending/nui-kit'
import type { InputField, InputValues, MenuItem } from '@missending/nui-kit'
import { buildMenu, parseAction, t } from './format'
import { nui } from './messages'
import type { ActionResult, Callbacks, OpenPayload } from './messages'

type DialogKind = 'rename' | 'transfer' | 'impound'

interface DialogState {
  kind: DialogKind
  plate?: string
}

function Garage() {
  const { notify } = useNotifications()
  const progress = useProgress()
  const [open, setOpen] = useState(false)
  const [data, setData] = useState<OpenPayload | null>(null)
  const [dialog, setDialog] = useState<DialogState | null>(null)

  nui.useEvent('garage:open', (payload) => {
    setData(payload)
    setDialog(null)
    setOpen(true)
  })

  nui.useEvent('garage:update', (payload) => {
    setData((current) => (current ? { ...current, ...payload } : current))
  })

  nui.useEvent('garage:close', () => {
    setOpen(false)
    setDialog(null)
  })

  nui.useEvent('garage:progress', ({ label, duration }) => {
    progress.start({ label, duration })
  })

  const strings = useMemo(() => data?.strings ?? {}, [data])

  const items = useMemo<MenuItem[]>(() => {
    if (!data) return []
    return buildMenu({
      garage: data.garage,
      vehicles: data.vehicles,
      strings: data.strings,
      canImpound: data.canImpound,
      inVehicle: data.inVehicle,
    })
  }, [data])

  const close = useCallback(() => {
    setOpen(false)
    setDialog(null)
    void nui.fetch('close', {}, { ok: true })
  }, [])

  const run = useCallback(
    async <K extends keyof Callbacks>(name: K, req: Callbacks[K]['req']) => {
      let result: ActionResult
      try {
        result = await nui.fetch(name, req, { ok: true })
      } catch (err) {
        notify({ type: 'error', message: String(err) })
        return
      }
      if (!result || !result.ok) {
        notify({ type: 'error', message: result?.message ?? result?.error ?? 'error' })
      }
    },
    [notify],
  )

  const onSelect = useCallback(
    (item: MenuItem) => {
      const { action, plate } = parseAction(item.id)
      if (action === 'store') {
        void run('store', {})
        return
      }
      if (action === 'impound') {
        setDialog({ kind: 'impound' })
        return
      }
      if (!plate) return
      if (action === 'retrieve') {
        void run('retrieve', { plate })
      } else if (action === 'rename' || action === 'transfer') {
        setDialog({ kind: action, plate })
      }
    },
    [run],
  )

  const dialogFields = useMemo<InputField[]>(() => {
    if (!dialog) return []
    if (dialog.kind === 'rename') {
      return [
        {
          name: 'nickname',
          label: t(strings, 'nickname'),
          type: 'text',
          max: 32,
          pattern: "^[\\w\\s\\-.']*$",
          placeholder: dialog.plate,
        },
      ]
    }
    if (dialog.kind === 'transfer') {
      return [
        {
          name: 'target',
          label: t(strings, 'target'),
          type: 'number',
          required: true,
          min: 1,
          max: 65535,
        },
      ]
    }
    return [
      {
        name: 'reason',
        label: t(strings, 'reason'),
        type: 'textarea',
        required: true,
        max: 128,
      },
    ]
  }, [dialog, strings])

  const onDialogSubmit = useCallback(
    (values: InputValues) => {
      if (!dialog) return
      const current = dialog
      setDialog(null)
      if (current.kind === 'rename' && current.plate) {
        void run('rename', { plate: current.plate, nickname: String(values.nickname ?? '') })
      } else if (current.kind === 'transfer' && current.plate) {
        void run('transfer', { plate: current.plate, target: Number(values.target) })
      } else if (current.kind === 'impound') {
        void run('impound', { reason: String(values.reason ?? '') })
      }
    },
    [dialog, run],
  )

  const dialogTitle = dialog
    ? dialog.kind === 'impound'
      ? t(strings, 'impound_nearby')
      : `${t(strings, dialog.kind)} ${dialog.plate ?? ''}`.trim()
    : ''

  return (
    <>
      <Menu
        open={open && !dialog}
        title={data?.garage.label ?? ''}
        subtitle={data ? t(strings, data.garage.type) : undefined}
        items={items}
        onSelect={onSelect}
        onBack={close}
        onClose={close}
        position="left"
        maxVisible={10}
      />
      <InputDialog
        open={dialog !== null}
        title={dialogTitle}
        fields={dialogFields}
        onSubmit={onDialogSubmit}
        onCancel={() => setDialog(null)}
        submitLabel={t(strings, 'confirm')}
        cancelLabel={t(strings, 'cancel')}
      />
      <ProgressBar {...progress.props} position="bottom" />
      <NotificationStack position="top-right" />
    </>
  )
}

export function App() {
  return (
    <NuiProvider listenToNui>
      <Garage />
    </NuiProvider>
  )
}
