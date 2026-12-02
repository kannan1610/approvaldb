import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { Plus, Search, XCircle, AlertCircle, RotateCcw } from 'lucide-react';
import { requestsApi } from '../api/requests';
import { useAuth } from '../context/AuthContext';
import Modal from '../components/Modal';
import StatusBadge from '../components/StatusBadge';
import DataTable from '../components/DataTable';
import MultiSelect from '../components/MultiSelect';
import { confirmAction } from '../utils/swal';
import { notifyError, notifySuccess } from '../utils/toast';

const STATUS_OPTIONS = [
  { value: 'PENDING', label: 'Pending' },
  { value: 'APPROVED', label: 'Approved' },
  { value: 'REJECTED', label: 'Rejected' },
  { value: 'RETURNED', label: 'Returned' },
  { value: 'CANCELLED', label: 'Cancelled' }
];

export default function RequestsPage() {
  const { user, hasPermission, hasRole } = useAuth();
  const [requests, setRequests] = useState([]);
  const [workflows, setWorkflows] = useState([]);
  const [pagination, setPagination] = useState({ page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
  const [search, setSearch] = useState('');
  const [selectedStatuses, setSelectedStatuses] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  const [modalOpen, setModalOpen] = useState(false);
  const [editingRequest, setEditingRequest] = useState(null);
  const [workflowVersionId, setWorkflowVersionId] = useState('');
  const [requestTitle, setRequestTitle] = useState('');
  const [requestDescription, setRequestDescription] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [formError, setFormError] = useState('');

  const fetchRequests = useCallback(async (page = 1) => {
    setLoading(true);
    setError('');
    try {
      const singleStatus = selectedStatuses.length === 1 ? selectedStatuses[0] : '';
      const res = await requestsApi.list({
        page,
        limit: 10,
        search: search.trim(),
        status: singleStatus
      });
      setRequests(res.data || []);
      setPagination(res.pagination || { page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
    } catch (err) {
      const msg = err.message || 'Failed to load requests';
      setError(msg);
      notifyError(msg);
    } finally {
      setLoading(false);
    }
  }, [search, selectedStatuses]);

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

  const filteredRequests = useMemo(() => {
    if (selectedStatuses.length <= 1) return requests;
    const allowed = new Set(selectedStatuses);
    return requests.filter((r) => allowed.has(r.requestStatus));
  }, [requests, selectedStatuses]);

  const openModal = () => {
    setEditingRequest(null);
    setFormError('');
    setRequestTitle('');
    setRequestDescription('');
    if (!workflowVersionId && workflows.length > 0) {
      setWorkflowVersionId(String(workflows[0].workflowVersionId));
    }
    setModalOpen(true);
  };

  const openResubmitModal = useCallback((req) => {
    setEditingRequest(req);
    setFormError('');
    setWorkflowVersionId(String(req.workflowVersionId));
    setRequestTitle(req.requestTitle || '');
    setRequestDescription(req.requestDescription || '');
    setModalOpen(true);
  }, []);

  const handleCreate = async (e) => {
    e.preventDefault();
    setFormError('');
    setSubmitting(true);

    try {
      if (editingRequest) {
        await requestsApi.update(editingRequest.requestId, {
          requestTitle: requestTitle.trim(),
          requestDescription: requestDescription.trim()
        });
        await requestsApi.resubmit(editingRequest.requestId);
        const msg = `Resubmitted ${editingRequest.requestNumber} successfully`;
        setNotice(msg);
        notifySuccess(msg);
      } else {
        const res = await requestsApi.create({
          workflowVersionId: Number(workflowVersionId),
          requestTitle: requestTitle.trim(),
          requestDescription: requestDescription.trim(),
          requestData: {
            description: requestDescription.trim(),
            submittedFrom: 'web-ui'
          }
        });
        const msg = `Submitted ${res.data?.requestNumber || 'request'} successfully`;
        setNotice(msg);
        notifySuccess(msg);
      }
      setModalOpen(false);
      setEditingRequest(null);
      fetchRequests(1);
    } catch (err) {
      const detail = err.errors && Object.keys(err.errors).length
        ? Object.values(err.errors).join(', ')
        : err.message;
      const msg = detail || 'Failed to submit request';
      setFormError(msg);
      notifyError(msg);
    } finally {
      setSubmitting(false);
    }
  };

  const handleCancel = useCallback(async (req) => {
    const confirmed = await confirmAction({
      title: `Cancel ${req.requestNumber}?`,
      text: `Are you sure you want to cancel "${req.requestTitle}"? This action cannot be undone.`,
      confirmText: 'Yes, Cancel Request',
      cancelText: 'Keep Request',
      icon: 'warning',
      confirmVariant: 'danger'
    });
    if (!confirmed) return;

    setError('');
    try {
      await requestsApi.cancel(req.requestId);
      const msg = `Cancelled ${req.requestNumber}`;
      setNotice(msg);
      notifySuccess(msg);
      fetchRequests(pagination.page);
    } catch (err) {
      const msg = err.message || 'Failed to cancel request';
      setError(msg);
      notifyError(msg);
    }
  }, [fetchRequests, pagination.page]);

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
        accessorKey: 'submittedByName',
        header: 'Submitted By'
      },
      {
        accessorKey: 'currentStepName',
        header: 'Current Step',
        cell: ({ row }) => {
          const r = row.original;
          return r.currentStepName ? `${r.currentStepName} (${r.currentStepOrder}/${r.totalSteps})` : '—';
        }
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
      },
      {
        id: 'actions',
        header: 'Actions',
        enableSorting: false,
        meta: { align: 'right' },
        cell: ({ row }) => {
          const r = row.original;
          const canCancel =
            r.requestStatus === 'PENDING' &&
            hasPermission('REQUEST_CANCEL') &&
            (r.submittedBy === user?.userId || hasRole('Admin'));
          const canResubmit =
            r.requestStatus === 'RETURNED' &&
            hasPermission('REQUEST_CREATE') &&
            (r.submittedBy === user?.userId || hasRole('Admin'));

          return (
            <div style={{ display: 'inline-flex', gap: 6, justifyContent: 'flex-end' }}>
              {canResubmit && (
                <button
                  type="button"
                  className="btn btn-primary btn-sm"
                  onClick={() => openResubmitModal(r)}
                  title="Edit and resubmit returned request"
                >
                  <RotateCcw size={14} /> Edit & Resubmit
                </button>
              )}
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
            </div>
          );
        }
      }
    ],
    [handleCancel, hasPermission, hasRole, openResubmitModal, user?.userId]
  );

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Requests</h1>
          <p className="page-subtitle">Submit and track leave, purchase, expense, and IT access requests.</p>
        </div>
        {hasPermission('REQUEST_CREATE') && (
          <div className="page-header-actions">
            <button type="button" className="btn btn-primary" onClick={openModal}>
              <Plus size={16} />
              <span>New Request</span>
            </button>
          </div>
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
        <DataTable
          columns={columns}
          data={filteredRequests}
          loading={loading}
          loadingMessage="Loading requests..."
          emptyMessage='No requests found. Click "New Request" to submit one.'
          pagination={pagination}
          onPageChange={fetchRequests}
          getRowId={(row) => String(row.requestId)}
          toolbar={
            <div className="toolbar">
              <div className="toolbar-search">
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

              <div className="toolbar-filter">
                <MultiSelect
                  options={STATUS_OPTIONS}
                  value={selectedStatuses}
                  onChange={setSelectedStatuses}
                  placeholder="Filter by status..."
                  ariaLabel="Filter requests by status"
                />
              </div>
            </div>
          }
        />
      </div>

      <Modal
        isOpen={modalOpen}
        onClose={() => setModalOpen(false)}
        title={editingRequest ? `Edit & Resubmit — ${editingRequest.requestNumber}` : 'Submit Approval Request'}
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
              {submitting ? 'Submitting...' : editingRequest ? 'Save & Resubmit' : 'Submit Request'}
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
              disabled={Boolean(editingRequest)}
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
              type="text"
              className="form-control"
              value={requestTitle}
              onChange={(e) => setRequestTitle(e.target.value)}
              placeholder="e.g., Annual Leave — 3 Days"
              required
            />
          </div>

          <div className="form-group">
            <label className="form-label">Description / Justification</label>
            <textarea
              className="form-control"
              rows={3}
              value={requestDescription}
              onChange={(e) => setRequestDescription(e.target.value)}
              placeholder="Provide details for approvers..."
            />
          </div>
        </form>
      </Modal>
    </div>
  );
}
