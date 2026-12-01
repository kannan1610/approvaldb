import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { Check, X, RotateCcw, AlertCircle } from 'lucide-react';
import { approvalsApi } from '../api/approvals';
import StatusBadge from '../components/StatusBadge';
import Modal from '../components/Modal';
import DataTable from '../components/DataTable';
import { notifyError, notifySuccess } from '../utils/toast';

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
      const msg = err.message || 'Failed to load approval tasks';
      setError(msg);
      notifyError(msg);
    } finally {
      setLoading(false);
    }
  }, [tab]);

  useEffect(() => {
    fetchTasks(1);
  }, [fetchTasks]);

  const openActionModal = useCallback((task, action) => {
    setModalError('');
    setComments('');
    setActionModal({ task, action });
  }, []);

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

      const msg = `${task.requestNumber} marked as ${action}`;
      setNotice(msg);
      notifySuccess(msg);
      setActionModal(null);
      setComments('');
      fetchTasks(pagination.page);
    } catch (err) {
      const detail = err.errors && Object.keys(err.errors).length
        ? Object.values(err.errors).join(', ')
        : err.message;
      const msg = detail || 'Failed to process approval action';
      setModalError(msg);
      notifyError(msg);
    } finally {
      setSubmitting(false);
    }
  };

  const columns = useMemo(() => {
    const base = [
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
        accessorKey: 'stepName',
        header: 'Step (Mode)',
        cell: ({ row }) => {
          const t = row.original;
          return (
            <>
              {t.stepName} <span className="badge badge-muted">{t.approvalMode}</span>
            </>
          );
        }
      },
      {
        accessorKey: 'taskStatus',
        header: 'Status',
        cell: (info) => <StatusBadge status={info.getValue()} />
      },
      {
        id: 'date',
        header: tab === 'PENDING' ? 'Due Date' : 'Action Date',
        accessorFn: (row) => (tab === 'PENDING' ? row.dueAt : row.actionTakenAt),
        cell: (info) => (
          <span style={{ color: 'var(--text-muted)' }}>
            {info.getValue() ? String(info.getValue()).slice(0, 10) : '—'}
          </span>
        )
      }
    ];

    if (tab === 'PENDING') {
      base.push({
        id: 'actions',
        header: 'Actions',
        enableSorting: false,
        meta: { align: 'right' },
        cell: ({ row }) => {
          const t = row.original;
          return (
            <div style={{ display: 'inline-flex', gap: 6, flexWrap: 'wrap', justifyContent: 'flex-end' }}>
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
          );
        }
      });
    }

    return base;
  }, [openActionModal, tab]);

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Approvals</h1>
          <p className="page-subtitle">Review assigned approval tasks and record your decision.</p>
        </div>
        <div className="page-header-actions">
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
        <DataTable
          columns={columns}
          data={tasks}
          loading={loading}
          loadingMessage="Loading approvals..."
          emptyMessage={`No ${tab.toLowerCase()} approval tasks found.`}
          pagination={pagination}
          onPageChange={fetchTasks}
          getRowId={(row) => String(row.approvalTaskId)}
        />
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
