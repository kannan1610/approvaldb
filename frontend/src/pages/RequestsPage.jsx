import React, { useCallback, useEffect, useState } from 'react';
import { Plus, Search, XCircle, AlertCircle } from 'lucide-react';
import { requestsApi } from '../api/requests';
import { useAuth } from '../context/AuthContext';
import Modal from '../components/Modal';
import StatusBadge from '../components/StatusBadge';

export default function RequestsPage() {
  const { user, hasPermission, hasRole } = useAuth();
  const [requests, setRequests] = useState([]);
  const [workflows, setWorkflows] = useState([]);
  const [pagination, setPagination] = useState({ page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  const [modalOpen, setModalOpen] = useState(false);
  const [workflowVersionId, setWorkflowVersionId] = useState('');
  const [requestTitle, setRequestTitle] = useState('');
  const [requestDescription, setRequestDescription] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [formError, setFormError] = useState('');

  const fetchRequests = useCallback(async (page = 1) => {
    setLoading(true);
    setError('');
    try {
      const res = await requestsApi.list({
        page,
        limit: 10,
        search: search.trim(),
        status: statusFilter
      });
      setRequests(res.data || []);
      setPagination(res.pagination || { page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
    } catch (err) {
      setError(err.message || 'Failed to load requests');
    } finally {
      setLoading(false);
    }
  }, [search, statusFilter]);

  useEffect(() => {
    fetchRequests(1);
  }, [fetchRequests]);

  useEffect(() => {
    requestsApi
      .listPublishedWorkflows()
      .then((res) => {
        const list = res.data || [];
        setWorkflows(list);
        if (list.length > 0) {
          setWorkflowVersionId(String(list[0].workflowVersionId));
        }
      })
      .catch(() => {
        // Handled when user opens modal or requests fail
      });
  }, []);

  const openModal = () => {
    setFormError('');
    setRequestTitle('');
    setRequestDescription('');
    if (!workflowVersionId && workflows.length > 0) {
      setWorkflowVersionId(String(workflows[0].workflowVersionId));
    }
    setModalOpen(true);
  };

  const handleCreate = async (e) => {
    e.preventDefault();
    setFormError('');
    setSubmitting(true);

    try {
      const res = await requestsApi.create({
        workflowVersionId: Number(workflowVersionId),
        requestTitle: requestTitle.trim(),
        requestDescription: requestDescription.trim(),
        requestData: {
          description: requestDescription.trim(),
          submittedFrom: 'web-ui'
        }
      });
      setNotice(`Submitted ${res.data?.requestNumber || 'request'} successfully`);
      setModalOpen(false);
      fetchRequests(1);
    } catch (err) {
      const detail = err.errors && Object.keys(err.errors).length
        ? Object.values(err.errors).join(', ')
        : err.message;
      setFormError(detail || 'Failed to submit request');
    } finally {
      setSubmitting(false);
    }
  };

  const handleCancel = async (req) => {
    if (!window.confirm(`Cancel request ${req.requestNumber}?`)) return;
    setError('');
    try {
      await requestsApi.cancel(req.requestId);
      setNotice(`Cancelled ${req.requestNumber}`);
      fetchRequests(pagination.page);
    } catch (err) {
      setError(err.message || 'Failed to cancel request');
    }
  };

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Requests</h1>
          <p className="page-subtitle">Submit and track leave, purchase, expense, and IT access requests.</p>
        </div>
        {hasPermission('REQUEST_CREATE') && (
          <button type="button" className="btn btn-primary" onClick={openModal}>
            <Plus size={16} />
            <span>New Request</span>
          </button>
        )}
      </div>

      {notice && (
        <div className="alert alert-success">
          <span>{notice}</span>
        </div>
      )}

      {error && (
        <div className="alert alert-error">
          <AlertCircle size={18} style={{ flexShrink: 0, marginTop: 1 }} />
          <span>{error}</span>
        </div>
      )}

      <div className="card">
        <div className="toolbar">
          <div style={{ position: 'relative', flex: '1 1 260px', maxWidth: 360 }}>
            <Search size={16} style={{ position: 'absolute', left: 11, top: 11, color: 'var(--text-muted)' }} />
            <input
              type="text"
              className="form-control"
              style={{ paddingLeft: 34 }}
              placeholder="Search request #, title, workflow..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
          </div>

          <select
            className="form-control"
            style={{ width: 170 }}
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
          >
            <option value="">All Statuses</option>
            <option value="PENDING">Pending</option>
            <option value="APPROVED">Approved</option>
            <option value="REJECTED">Rejected</option>
            <option value="RETURNED">Returned</option>
            <option value="CANCELLED">Cancelled</option>
          </select>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Request #</th>
                <th>Title</th>
                <th>Workflow</th>
                <th>Submitted By</th>
                <th>Current Step</th>
                <th>Status</th>
                <th>Submitted</th>
                <th style={{ textAlign: 'right' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={8} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 28 }}>
                    Loading requests...
                  </td>
                </tr>
              ) : requests.length === 0 ? (
                <tr>
                  <td colSpan={8} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 28 }}>
                    No requests found. Click "New Request" to submit one.
                  </td>
                </tr>
              ) : (
                requests.map((r) => {
                  const canCancel =
                    r.requestStatus === 'PENDING' &&
                    hasPermission('REQUEST_CANCEL') &&
                    (r.submittedBy === user?.userId || hasRole('Admin'));

                  return (
                    <tr key={r.requestId}>
                      <td style={{ fontWeight: 600 }}>{r.requestNumber}</td>
                      <td>{r.requestTitle}</td>
                      <td>{r.workflowName}</td>
                      <td>{r.submittedByName}</td>
                      <td>
                        {r.currentStepName
                          ? `${r.currentStepName} (${r.currentStepOrder}/${r.totalSteps})`
                          : '—'}
                      </td>
                      <td><StatusBadge status={r.requestStatus} /></td>
                      <td style={{ color: 'var(--text-muted)' }}>
                        {r.submittedAt ? r.submittedAt.slice(0, 10) : '—'}
                      </td>
                      <td style={{ textAlign: 'right' }}>
                        {canCancel && (
                          <button
                            type="button"
                            className="btn btn-danger btn-sm"
                            onClick={() => handleCancel(r)}
                            title="Cancel request"
                          >
                            <XCircle size={14} /> Cancel
                          </button>
                        )}
                      </td>
                    </tr>
                  );
                })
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
              onClick={() => fetchRequests(pagination.page - 1)}
            >
              Previous
            </button>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              disabled={pagination.page >= pagination.totalPages}
              onClick={() => fetchRequests(pagination.page + 1)}
            >
              Next
            </button>
          </div>
        </div>
      </div>

      <Modal
        isOpen={modalOpen}
        onClose={() => setModalOpen(false)}
        title="Submit Approval Request"
        footer={
          <>
            <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
              Cancel
            </button>
            <button
              type="submit"
              form="request-form"
              className="btn btn-primary"
              disabled={submitting || workflows.length === 0}
            >
              {submitting ? 'Submitting...' : 'Submit Request'}
            </button>
          </>
        }
      >
        {formError && <div className="alert alert-error">{formError}</div>}
        <form id="request-form" onSubmit={handleCreate}>
          <div className="form-group">
            <label className="form-label">Workflow Type</label>
            <select
              className="form-control"
              value={workflowVersionId}
              onChange={(e) => setWorkflowVersionId(e.target.value)}
              required
            >
              {workflows.length === 0 ? (
                <option value="">No published workflows available</option>
              ) : (
                workflows.map((wf) => (
                  <option key={wf.workflowVersionId} value={wf.workflowVersionId}>
                    {wf.workflowName} (v{wf.versionNumber})
                  </option>
                ))
              )}
            </select>
          </div>
          <div className="form-group">
            <label className="form-label">Request Title</label>
            <input
              className="form-control"
              value={requestTitle}
              onChange={(e) => setRequestTitle(e.target.value)}
              placeholder="e.g., Annual Leave Dec 10-12"
              required
            />
          </div>
          <div className="form-group">
            <label className="form-label">Details / Justification</label>
            <textarea
              className="form-control"
              rows={3}
              value={requestDescription}
              onChange={(e) => setRequestDescription(e.target.value)}
              placeholder="Provide supporting details..."
            />
          </div>
        </form>
      </Modal>
    </div>
  );
}
