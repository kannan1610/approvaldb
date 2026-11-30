import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { Clock, CheckCircle2, FileText, GitBranch, ArrowRight } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { requestsApi } from '../api/requests';
import StatusBadge from '../components/StatusBadge';

export default function DashboardPage() {
  const { user, hasPermission } = useAuth();
  const [recentRequests, setRecentRequests] = useState([]);
  const [totalRequests, setTotalRequests] = useState(0);
  const [workflowCount, setWorkflowCount] = useState(0);

  useEffect(() => {
    requestsApi
      .list({ page: 1, limit: 5 })
      .then((res) => {
        setRecentRequests(res.data || []);
        setTotalRequests(res.pagination?.totalRecords || 0);
      })
      .catch(() => {});

    requestsApi
      .listPublishedWorkflows()
      .then((res) => setWorkflowCount((res.data || []).length))
      .catch(() => {});
  }, []);

  const pendingCount = recentRequests.filter((r) => r.requestStatus === 'PENDING').length;
  const approvedCount = recentRequests.filter((r) => r.requestStatus === 'APPROVED').length;

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Welcome back, {user?.firstName}</h1>
          <p className="page-subtitle">
            Monitor approval pipelines, pending tasks, and recent workflow activity.
          </p>
        </div>
        <div style={{ display: 'flex', gap: 10 }}>
          <Link to="/requests" className="btn btn-primary">
            <FileText size={16} />
            <span>Submit Request</span>
          </Link>
          {hasPermission('USER_VIEW') && (
            <Link to="/users" className="btn btn-secondary">
              <span>Manage Users</span>
              <ArrowRight size={16} />
            </Link>
          )}
        </div>
      </div>

      <div className="stats-grid">
        <div className="stat-card">
          <div>
            <div className="stat-label">Pending Requests</div>
            <div className="stat-value">{pendingCount}</div>
          </div>
          <div className="stat-icon" style={{ background: 'var(--warning-soft)', color: 'var(--warning)' }}>
            <Clock size={22} />
          </div>
        </div>

        <div className="stat-card">
          <div>
            <div className="stat-label">Total Requests</div>
            <div className="stat-value">{totalRequests}</div>
          </div>
          <div className="stat-icon" style={{ background: 'var(--primary-soft)', color: 'var(--primary)' }}>
            <FileText size={22} />
          </div>
        </div>

        <div className="stat-card">
          <div>
            <div className="stat-label">Approved (Recent)</div>
            <div className="stat-value">{approvedCount}</div>
          </div>
          <div className="stat-icon" style={{ background: 'var(--success-soft)', color: 'var(--success)' }}>
            <CheckCircle2 size={22} />
          </div>
        </div>

        <div className="stat-card">
          <div>
            <div className="stat-label">Published Workflows</div>
            <div className="stat-value">{workflowCount}</div>
          </div>
          <div className="stat-icon" style={{ background: '#f3e8ff', color: '#7e22ce' }}>
            <GitBranch size={22} />
          </div>
        </div>
      </div>

      <div className="card">
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16 }}>
          <h2 style={{ fontSize: '1.05rem', fontWeight: 700 }}>Recent Approval Requests</h2>
          <Link to="/requests" style={{ fontSize: '0.85rem', color: 'var(--primary)', fontWeight: 600 }}>
            View all requests
          </Link>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Request #</th>
                <th>Title</th>
                <th>Workflow</th>
                <th>Current Step</th>
                <th>Status</th>
                <th>Submitted</th>
              </tr>
            </thead>
            <tbody>
              {recentRequests.length === 0 ? (
                <tr>
                  <td colSpan={6} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 24 }}>
                    No requests submitted yet.
                  </td>
                </tr>
              ) : (
                recentRequests.map((row) => (
                  <tr key={row.requestId}>
                    <td style={{ fontWeight: 600 }}>{row.requestNumber}</td>
                    <td>{row.requestTitle}</td>
                    <td>{row.workflowName}</td>
                    <td>{row.currentStepName || '—'}</td>
                    <td><StatusBadge status={row.requestStatus} /></td>
                    <td style={{ color: 'var(--text-muted)' }}>
                      {row.submittedAt ? row.submittedAt.slice(0, 10) : '—'}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
