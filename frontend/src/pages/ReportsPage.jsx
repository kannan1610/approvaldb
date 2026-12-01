import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { AlertCircle } from 'lucide-react';
import { reportsApi } from '../api/reports';
import StatusBadge from '../components/StatusBadge';
import DataTable from '../components/DataTable';
import { notifyError } from '../utils/toast';

export default function ReportsPage() {
  const [summary, setSummary] = useState([]);
  const [auditLogs, setAuditLogs] = useState([]);
  const [pagination, setPagination] = useState({ page: 1, limit: 15, totalRecords: 0, totalPages: 0 });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const fetchReportsAndAudit = useCallback(async (page = 1) => {
    setLoading(true);
    setError('');
    try {
      const [summaryRes, auditRes] = await Promise.all([
        reportsApi.approvalsSummary(),
        reportsApi.auditLogs({ page, limit: 15 })
      ]);
      setSummary(summaryRes.data || []);
      setAuditLogs(auditRes.data || []);
      setPagination(auditRes.pagination || { page: 1, limit: 15, totalRecords: 0, totalPages: 0 });
    } catch (err) {
      const msg = err.message || 'Failed to load reports and audit logs';
      setError(msg);
      notifyError(msg);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchReportsAndAudit(1);
  }, [fetchReportsAndAudit]);

  const summaryColumns = useMemo(
    () => [
      {
        accessorKey: 'requestStatus',
        header: 'Request Status',
        cell: (info) => <StatusBadge status={info.getValue()} />
      },
      {
        accessorKey: 'requestCount',
        header: 'Total Requests',
        cell: (info) => <span style={{ fontWeight: 600 }}>{info.getValue()}</span>
      },
      {
        accessorKey: 'avgResolutionHours',
        header: 'Avg. Resolution Time',
        cell: (info) => `${info.getValue()} hrs`
      }
    ],
    []
  );

  const auditColumns = useMemo(
    () => [
      {
        accessorKey: 'createdAt',
        header: 'Timestamp (UTC)',
        cell: (info) => (
          <span style={{ color: 'var(--text-muted)', whiteSpace: 'nowrap' }}>
            {String(info.getValue() || '').replace('T', ' ').replace('Z', '')}
          </span>
        )
      },
      {
        accessorKey: 'userName',
        header: 'User',
        cell: (info) => <span style={{ fontWeight: 600 }}>{info.getValue()}</span>
      },
      {
        accessorKey: 'entityName',
        header: 'Entity'
      },
      {
        accessorKey: 'entityId',
        header: 'Entity ID'
      },
      {
        accessorKey: 'action',
        header: 'Action',
        cell: (info) => <span className="badge badge-info">{info.getValue()}</span>
      },
      {
        id: 'details',
        header: 'Details',
        accessorFn: (row) => row.newValues || row.oldValues || '—',
        cell: (info) => (
          <span
            style={{
              display: 'inline-block',
              maxWidth: 280,
              overflow: 'hidden',
              textOverflow: 'ellipsis',
              whiteSpace: 'nowrap',
              color: 'var(--text-muted)'
            }}
          >
            {info.getValue()}
          </span>
        )
      },
      {
        accessorKey: 'ipAddress',
        header: 'IP Address',
        cell: (info) => <span style={{ color: 'var(--text-muted)' }}>{info.getValue() || '—'}</span>
      }
    ],
    []
  );

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Reports & Audit</h1>
          <p className="page-subtitle">Live approval resolution metrics and immutable system audit trail.</p>
        </div>
      </div>

      {error && (
        <div className="alert alert-error">
          <AlertCircle size={18} style={{ flexShrink: 0, marginTop: 1 }} />
          <span>{error}</span>
        </div>
      )}

      <div className="card" style={{ marginBottom: 24 }}>
        <h2 style={{ fontSize: '1.05rem', fontWeight: 700, marginBottom: 14 }}>Approval Resolution Summary</h2>
        <DataTable
          columns={summaryColumns}
          data={summary}
          loading={loading}
          loadingMessage="Loading summary..."
          emptyMessage="No request data recorded yet."
          getRowId={(row) => String(row.requestStatus)}
        />
      </div>

      <div className="card">
        <h2 style={{ fontSize: '1.05rem', fontWeight: 700, marginBottom: 14 }}>System Audit Trail</h2>
        <DataTable
          columns={auditColumns}
          data={auditLogs}
          loading={loading}
          loadingMessage="Loading audit logs..."
          emptyMessage="No audit records found."
          pagination={pagination}
          onPageChange={fetchReportsAndAudit}
          getRowId={(row) => String(row.auditLogId)}
        />
      </div>
    </div>
  );
}
