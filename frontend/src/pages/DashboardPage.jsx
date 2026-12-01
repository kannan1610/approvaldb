import React, { useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { Clock, CheckCircle2, FileText, GitBranch, ArrowRight } from 'lucide-react';
import {
  ResponsiveContainer,
  PieChart,
  Pie,
  Cell,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  Legend
} from 'recharts';
import { useAuth } from '../context/AuthContext';
import { requestsApi } from '../api/requests';
import { reportsApi } from '../api/reports';
import StatusBadge from '../components/StatusBadge';
import DataTable from '../components/DataTable';

const STATUS_COLORS = {
  APPROVED: '#16a34a',
  PENDING: '#d97706',
  REJECTED: '#dc2626',
  RETURNED: '#2563eb',
  CANCELLED: '#64748b',
  DRAFT: '#0ea5e9'
};

export default function DashboardPage() {
  const { user, hasPermission } = useAuth();
  const [recentRequests, setRecentRequests] = useState([]);
  const [totalRequests, setTotalRequests] = useState(0);
  const [workflowCount, setWorkflowCount] = useState(0);
  const [statusSummary, setStatusSummary] = useState([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let active = true;
    setLoading(true);

    Promise.allSettled([
      requestsApi.list({ page: 1, limit: 10 }),
      requestsApi.listPublishedWorkflows(),
      reportsApi.approvalsSummary()
    ]).then(([reqRes, wfRes, summaryRes]) => {
      if (!active) return;

      if (reqRes.status === 'fulfilled') {
        setRecentRequests(reqRes.value.data || []);
        setTotalRequests(reqRes.value.pagination?.totalRecords || 0);
      }

      if (wfRes.status === 'fulfilled') {
        setWorkflowCount((wfRes.value.data || []).length);
      }

      if (summaryRes.status === 'fulfilled') {
        setStatusSummary(summaryRes.value.data || []);
      }

      setLoading(false);
    });

    return () => {
      active = false;
    };
  }, []);

  const pendingCount = useMemo(() => {
    const fromSummary = statusSummary.find((s) => s.requestStatus === 'PENDING');
    if (fromSummary) return Number(fromSummary.requestCount || 0);
    return recentRequests.filter((r) => r.requestStatus === 'PENDING').length;
  }, [statusSummary, recentRequests]);

  const approvedCount = useMemo(() => {
    const fromSummary = statusSummary.find((s) => s.requestStatus === 'APPROVED');
    if (fromSummary) return Number(fromSummary.requestCount || 0);
    return recentRequests.filter((r) => r.requestStatus === 'APPROVED').length;
  }, [statusSummary, recentRequests]);

  const statusChartData = useMemo(() => {
    if (statusSummary.length > 0) {
      return statusSummary.map((item) => ({
        name: item.requestStatus,
        count: Number(item.requestCount || 0),
        avgHours: Number(item.avgResolutionHours || 0)
      }));
    }

    const counts = recentRequests.reduce((acc, r) => {
      const key = r.requestStatus || 'UNKNOWN';
      acc[key] = (acc[key] || 0) + 1;
      return acc;
    }, {});

    return Object.entries(counts).map(([name, count]) => ({
      name,
      count,
      avgHours: 0
    }));
  }, [statusSummary, recentRequests]);

  const workflowChartData = useMemo(() => {
    const grouped = recentRequests.reduce((acc, r) => {
      const wf = r.workflowName || 'Other';
      if (!acc[wf]) {
        acc[wf] = { workflow: wf, total: 0, pending: 0, approved: 0 };
      }
      acc[wf].total += 1;
      if (r.requestStatus === 'PENDING') acc[wf].pending += 1;
      if (r.requestStatus === 'APPROVED') acc[wf].approved += 1;
      return acc;
    }, {});
    return Object.values(grouped);
  }, [recentRequests]);

  const columns = useMemo(
    () => [
      {
        accessorKey: 'requestNumber',
        header: 'Request #',
        cell: (info) => <span style={{ fontWeight: 600 }}>{info.getValue()}</span>
      },
      {
        accessorKey: 'requestTitle',
        header: 'Title'
      },
      {
        accessorKey: 'workflowName',
        header: 'Workflow'
      },
      {
        accessorKey: 'currentStepName',
        header: 'Current Step',
        cell: (info) => info.getValue() || '—'
      },
      {
        accessorKey: 'requestStatus',
        header: 'Status',
        cell: (info) => <StatusBadge status={info.getValue()} />
      },
      {
        accessorKey: 'submittedAt',
        header: 'Submitted',
        cell: (info) => (
          <span style={{ color: 'var(--text-muted)' }}>
            {info.getValue() ? String(info.getValue()).slice(0, 10) : '—'}
          </span>
        )
      }
    ],
    []
  );

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Welcome back, {user?.firstName}</h1>
          <p className="page-subtitle">
            Monitor approval pipelines, pending tasks, and recent workflow activity.
          </p>
        </div>
        <div className="page-header-actions">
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
            <div className="stat-label">Approved</div>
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

      <div className="charts-grid">
        <div className="chart-card">
          <h2 className="chart-title">Requests by Status</h2>
          <p className="chart-subtitle">Distribution across approval lifecycle states</p>
          <div className="chart-body">
            {statusChartData.length === 0 ? (
              <div className="table-state-cell">No request metrics available yet.</div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <PieChart>
                  <Pie
                    data={statusChartData}
                    dataKey="count"
                    nameKey="name"
                    cx="50%"
                    cy="50%"
                    innerRadius={55}
                    outerRadius={88}
                    paddingAngle={3}
                  >
                    {statusChartData.map((entry) => (
                      <Cell
                        key={entry.name}
                        fill={STATUS_COLORS[entry.name] || '#64748b'}
                      />
                    ))}
                  </Pie>
                  <Tooltip />
                  <Legend verticalAlign="bottom" height={36} />
                </PieChart>
              </ResponsiveContainer>
            )}
          </div>
        </div>

        <div className="chart-card">
          <h2 className="chart-title">Pipeline Volume by Workflow</h2>
          <p className="chart-subtitle">Recent requests grouped by workflow &amp; resolution</p>
          <div className="chart-body">
            {workflowChartData.length === 0 ? (
              <div className="table-state-cell">No workflow activity recorded yet.</div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={workflowChartData} margin={{ top: 10, right: 16, left: -12, bottom: 5 }}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#e2e8f0" />
                  <XAxis dataKey="workflow" tick={{ fontSize: 12 }} />
                  <YAxis allowDecimals={false} tick={{ fontSize: 12 }} />
                  <Tooltip />
                  <Legend verticalAlign="bottom" height={36} />
                  <Bar dataKey="total" name="Total" fill="#2563eb" radius={[4, 4, 0, 0]} />
                  <Bar dataKey="pending" name="Pending" fill="#d97706" radius={[4, 4, 0, 0]} />
                  <Bar dataKey="approved" name="Approved" fill="#16a34a" radius={[4, 4, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            )}
          </div>
        </div>
      </div>

      <div className="card">
        <div className="card-header-row">
          <h2 style={{ fontSize: '1.05rem', fontWeight: 700 }}>Recent Approval Requests</h2>
          <Link to="/requests" style={{ fontSize: '0.85rem', color: 'var(--primary)', fontWeight: 600 }}>
            View all requests
          </Link>
        </div>

        <DataTable
          columns={columns}
          data={recentRequests.slice(0, 5)}
          loading={loading}
          loadingMessage="Loading recent requests..."
          emptyMessage="No requests submitted yet."
          getRowId={(row) => String(row.requestId)}
        />
      </div>
    </div>
  );
}
