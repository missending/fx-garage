import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import { isEnvBrowser } from '@missending/nui-kit'
import '@missending/nui-kit/styles.css'
import './app.css'
import { App } from './App'
import { startBrowserPreview } from './dev'

createRoot(document.getElementById('root') as HTMLElement).render(
  <StrictMode>
    <App />
  </StrictMode>,
)

if (isEnvBrowser()) {
  startBrowserPreview()
}
