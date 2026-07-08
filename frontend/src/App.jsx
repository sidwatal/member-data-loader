import { useState } from 'react'
import FilesTab from './components/FilesTab'
import DataTab from './components/DataTab'

export default function App() {
  const [tab, setTab] = useState('files')

  return (
    <main className="container">
      <h1>Member Data Loader</h1>
      <nav className="tabs">
        <button className={tab === 'files' ? 'active' : ''} onClick={() => setTab('files')}>
          Files
        </button>
        <button className={tab === 'data' ? 'active' : ''} onClick={() => setTab('data')}>
          Data
        </button>
      </nav>
      {tab === 'files' ? <FilesTab /> : <DataTab />}
    </main>
  )
}
