import React, { useCallback, useEffect, useState } from 'react';
import { Check, X, RotateCcw, AlertCircle } from 'lucide-react';
import { approvalsApi } from '../api/approvals';
import StatusBadge from '../components/StatusBadge';
import Modal from '../components/Modal';

export default function ApprovalsPage() {
  const [tab, setTab] = useState('PENDING');
  const [tasks, setTasks] = useState([]);
  const [pagination, setPagination] = useState({ page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  const [actionModal, setActionModal] = useState(null);
  const [comments, setComments] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [modalError, setModalError] = useState('');

  const fetchTasks = useCallback(async (page = 1) => {
    setLoading(true);
    setError('');
    try {
      const res =
        tab === 'PENDING'
          ? await approvalsApi.pending({ page, limit: 10 })
          : await approvalsApi.completed({ page, limit: 10 });
      setTasks(res.data || []);
      setPagination(res.pagination || { page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
    } catch (err) {
      setError(err.message || 'Failed to load approval tasks');
    } finally {
      setLoading(false);
    }
  }, [tab]);

  useEffect(() => {
    fetchTasks(1);
  }, [fetchTasks]);

  const openActionModal = (task, action) => {
    setModalError('');
    setComments('');
    setActionModal({ task, action });
  };

  const handleConfirmAction = async () => {
    if (!actionModal) return;
    setModalError('');
    setSubmitting(true);

    try {
      const { task, action } = actionModal;
      if (action === 'APPROVED') {
        await approvalsApi.approve(task.approvalTaskId, comments);
      } else if (action === 'REJECTED') {
        await approvalsApi.reject(task.approvalTaskId, comments);
      } else if (action === 'RETURNED') {
        await approvalsApi.returnRequest(task.approvalTaskId, comments);
      }

      setNotice(`${task.requestNumber} marked as ${action}`);
      setActionModal(null);
      setComments('');
      fetchTasks(pagination.page);
    } catch (err) {
      const detail = err.errors && Object.keys(err.errors).length
        ? Object.values(err.errors).join(', ')
        : err.message;
      setModalError(detail || 'Failed to process approval action');
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Approvals</h1>
          <p className="page-subtitle">Review assigned approval tasks and record your decision.</p>
        </div>
        <div style={{ display: 'flex', gap: 8 }}>
          <button
            type="button"
            className={`btn ${tab === 'PENDING' ? 'btn-primary' : 'btn-secondary'}`}
            onClick={() => setTab('PENDING')}
          >
            Pending Tasks
          </button>
          <button
            type="button"
            className={`btn ${tab === 'COMPLETED' ? 'btn-primary' : 'btn-secondary'}`}
            onClick={() => setTab('COMPLETED')}
          >
            Completed History
          </button>
        </div>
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
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Request #</th>
                <th>Title</th>
                <th>Workflow</th>
                <th>Submitted By</th>
                <th>Step (Mode)</th>
                <th>Status</th>
                <th>{tab === 'PENDING' ? 'Due Date' : 'Action Date'}</th>
                {tab === 'PENDING' && <th style={{ textAlign: 'right' }}>Actions</th>}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={tab === 'PENDING' ? 8 : 7} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 28 }}>
                    Loading approvals...
                  </td>
                </tr>
              ) : tasks.length === 0 ? (
                <tr>
                  <td colSpan={tab === 'PENDING' ? 8 : 7} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 28 }}>
                    No {tab.toLowerCase()} approval tasks found.
                  </td>
                </tr>
              ) : (
                tasks.map((t) => (
                  <tr key={t.approvalTaskId}>
                    <td style={{ fontWeight: 600 }}>{t.requestNumber}</td>
                    <td>{t.requestTitle}</td>
                    <td>{t.workflowName}</td>
                    <td>{t.submittedByName}</td>
                    <td>
                      {t.stepName} <span className="badge badge-muted">{t.approvalMode}</span>
                    </td>
                    <td><StatusBadge status={t.taskStatus} /></td>
                    <td style={{ color: 'var(--text-muted)' }}>
                      {tab === 'PENDING'
                        ? (t.dueAt ? t.dueAt.slice(0, 10) : '—')
                        : (t.actionTakenAt ? t.actionTakenAt.slice(0, 10) : '—')}
                    </td>
                    {tab === 'PENDING' && (
                      <td style={{ textAlign: 'right' }}>
                        <div style={{ display: 'inline-flex', gap: 6 }}>
                          <button
                            type="button"
                            className="btn btn-success btn-sm"
                            onClick={() => openActionModal(t, 'APPROVED')}
                          >
                            <Check size={14} /> Approve
                          </button>
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            onClick={() => openActionModal(t, 'RETURNED')}
                          >
                            <RotateCcw size={14} /> Return
                          </button>
                          <button
                            type="button"
                            className="btn btn-danger btn-sm"
                            onClick={() => openActionModal(t, 'REJECTED')}
                          >
                            <X size={14} /> Reject
                          </button>
                        </div>
                      </td>
                    )}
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
              onClick={() => fetchTasks(pagination.page - 1)}
            >
              Previous
            </button>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              disabled={pagination.page >= pagination.totalPages}
              onClick={() => fetchTasks(pagination.page + 1)}
            >
              Next
            </button>
          </div>
        </div>
      </div>

      <Modal
        isOpen={Boolean(actionModal)}
        onClose={() => setActionModal(null)}
        title={actionModal ? `${actionModal.action} — ${actionModal.task.requestNumber}` : ''}
        footer={
          <>
            <button type="button" className="btn btn-secondary" onClick={() => setActionModal(null)}>
              Cancel
            </button>
            <button type="button" className="btn btn-primary" onClick={handleConfirmAction} disabled={submitting}>
              {submitting ? 'Processing...' : `Confirm ${actionModal?.action}`}
            </button>
          </>
        }
      >
        {modalError && <div className="alert alert-error">{modalError}</div>}
        <div className="form-group">
          <label className="form-label">
            Comments {actionModal?.action !== 'APPROVED' ? '(Required)' : '(Optional)'}
          </label>
          <textarea
            className="form-control"
            rows={3}
            value={comments}
            onChange={(e) => setComments(e.target.value)}
            placeholder="Add approval comments or reason..."
          />
        </div>
      </Modal>
    </div>
  );
}
