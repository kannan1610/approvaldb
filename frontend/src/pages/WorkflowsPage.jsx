import React from 'react';
import { Info, GitBranch } from 'lucide-react';
import StatusBadge from '../components/StatusBadge';

const WORKFLOWS = [
  {
    code: 'LEAVE_REQ',
    name: 'Employee Leave Request',
    version: 'v2',
    status: 'PUBLISHED',
    steps: ['1. Reporting Manager (ANY)', '2. HR Role (ANY)']
  },
  {
    code: 'PURCHASE_REQ',
    name: 'Purchase Request',
    version: 'v1',
    status: 'PUBLISHED',
    steps: ['1. Reporting Manager (ANY)', '2. Finance Role (ALL)', '3. Admin Director (ANY)']
  },
  {
    code: 'IT_ACCESS',
    name: 'IT Access Request',
    version: 'v3',
    status: 'DRAFT',
    steps: ['1. Reporting Manager (ANY)', '2. Security Team (ALL)']
  }
];

export default function WorkflowsPage() {
  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Workflows</h1>
          <p className="page-subtitle">Configure versioned approval workflows and multi-level step routing.</p>
        </div>
      </div>

      <div className="alert alert-info">
        <Info size={18} style={{ flexShrink: 0, marginTop: 1 }} />
        <span>
          Preview mode: Workflow builder and version management will connect to{' '}
          <code>/api/v1/workflows</code> once Phase 3 backend endpoints are added.
        </span>
      </div>

      <div style={{ display: 'grid', gap: 16 }}>
        {WORKFLOWS.map((wf) => (
          <div key={wf.code} className="card">
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                <GitBranch size={18} color="var(--primary)" />
                <span style={{ fontWeight: 700, fontSize: '1.05rem' }}>{wf.name}</span>
                <span className="badge badge-muted">{wf.code}</span>
                <span className="badge badge-info">{wf.version}</span>
              </div>
              <StatusBadge status={wf.status} />
            </div>

            <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
              {wf.steps.map((step) => (
                <div
                  key={step}
                  style={{
                    padding: '8px 12px',
                    background: 'var(--surface-muted)',
                    border: '1px solid var(--border)',
                    borderRadius: 8,
                    fontSize: '0.85rem',
                    fontWeight: 500
                  }}
                >
                  {step}
                </div>
              ))}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
