import React, { useCallback, useEffect, useState } from 'react';
import { AlertCircle } from 'lucide-react';
import { reportsApi } from '../api/reports';
import StatusBadge from '../components/StatusBadge';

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
      setError(err.message || 'Failed to load reports and audit logs');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchReportsAndAudit(1);
  }, [fetchReportsAndAudit]);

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
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Request Status</th>
                <th>Total Requests</th>
                <th>Avg. Resolution Time</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={3} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 20 }}>
                    Loading summary...
                  </td>
                </tr>
              ) : summary.length === 0 ? (
                <tr>
                  <td colSpan={3} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 20 }}>
                    No request data recorded yet.
                  </td>
                </tr>
              ) : (
                summary.map((row) => (
                  <tr key={row.requestStatus}>
                    <td><StatusBadge status={row.requestStatus} /></td>
                    <td style={{ fontWeight: 600 }}>{row.requestCount}</td>
                    <td>{row.avgResolutionHours} hrs</td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      <div className="card">
        <h2 style={{ fontSize: '1.05rem', fontWeight: 700, marginBottom: 14 }}>System Audit Trail</h2>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Timestamp (UTC)</th>
                <th>User</th>
                <th>Entity</th>
                <th>Entity ID</th>
                <th>Action</th>
                <th>Details</th>
                <th>IP Address</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={7} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 24 }}>
                    Loading audit logs...
                  </td>
                </tr>
              ) : auditLogs.length === 0 ? (
                <tr>
                  <td colSpan={7} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 24 }}>
                    No audit records found.
                  </td>
                </tr>
              ) : (
                auditLogs.map((log) => (
                  <tr key={log.auditLogId}>
                    <td style={{ color: 'var(--text-muted)', whiteSpace: 'nowrap' }}>
                      {log.createdAt.replace('T', ' ').replace('Z', '')}
                    </td>
                    <td style={{ fontWeight: 600 }}>{log.userName}</td>
                    <td>{log.entityName}</td>
                    <td>{log.entityId}</td>
                    <td><span className="badge badge-info">{log.action}</span></td>
                    <td style={{ maxWidth: 280, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap', color: 'var(--text-muted)' }}>
                      {log.newValues || log.oldValues || '—'}
                    </td>
                    <td style={{ color: 'var(--text-muted)' }}>{log.ipAddress || '—'}</td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>

        <div className="pagination">
          <span>
            Showing page {pagination.page} of {Math.max(pagination.totalPages, 1)} ({pagination.totalRecords} total)
          </span>
          <div style={{ display: 'flex', gap: 8 }}>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              disabled={pagination.page <= 1}
              onClick={() => fetchReportsAndAudit(pagination.page - 1)}
            >
              Previous
            </button>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              disabled={pagination.page >= pagination.totalPages}
              onClick={() => fetchReportsAndAudit(pagination.page + 1)}
            >
              Next
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
