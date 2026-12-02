import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { GitBranch, Plus, Edit3, CheckCircle, Copy, Archive, Trash2, AlertCircle } from 'lucide-react';
import { workflowsApi } from '../api/workflows';
import { useAuth } from '../context/AuthContext';
import StatusBadge from '../components/StatusBadge';
import MultiSelect from '../components/MultiSelect';
import Modal from '../components/Modal';
import { confirmAction } from '../utils/swal';
import { notifyError, notifySuccess } from '../utils/toast';

const WORKFLOW_STATUS_OPTIONS = [
  { value: 'PUBLISHED', label: 'Published' },
  { value: 'DRAFT', label: 'Draft' },
  { value: 'ARCHIVED', label: 'Archived' }
];

const emptyStep = () => ({
  stepName: '',
  approverType: 'MANAGER',
  approverRoleId: '',
  approverUserId: '',
  approvalMode: 'ANY',
  dueHours: 24
});

export default function WorkflowsPage() {
  const { hasPermission, hasRole } = useAuth();
  const canCreate = hasRole('Admin') || hasPermission('WORKFLOW_CREATE');
  const canUpdate = hasRole('Admin') || hasPermission('WORKFLOW_UPDATE');

  const [workflows, setWorkflows] = useState([]);
  const [roles, setRoles] = useState([]);
  const [selectedStatuses, setSelectedStatuses] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const [modalOpen, setModalOpen] = useState(false);
  const [editingWorkflow, setEditingWorkflow] = useState(null);
  const [editingVersionId, setEditingVersionId] = useState(null);
  const [workflowName, setWorkflowName] = useState('');
  const [workflowCode, setWorkflowCode] = useState('');
  const [description, setDescription] = useState('');
  const [steps, setSteps] = useState([emptyStep()]);
  const [submitting, setSubmitting] = useState(false);
  const [formError, setFormError] = useState('');

  const fetchWorkflows = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const [wfRes, rolesRes] = await Promise.all([
        workflowsApi.list(),
        workflowsApi.roles().catch(() => ({ data: [] }))
      ]);
      setWorkflows(wfRes.data || []);
      setRoles(rolesRes.data || []);
    } catch (err) {
      const msg = err.message || 'Failed to load workflows';
      setError(msg);
      notifyError(msg);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchWorkflows();
  }, [fetchWorkflows]);

  const filteredWorkflows = useMemo(() => {
    if (selectedStatuses.length === 0) return workflows;
    const allowed = new Set(selectedStatuses);
    return workflows.filter((wf) =>
      (wf.versions || []).some((v) => allowed.has(v.versionStatus))
    );
  }, [workflows, selectedStatuses]);

  const openCreateModal = () => {
    setEditingWorkflow(null);
    setEditingVersionId(null);
    setWorkflowName('');
    setWorkflowCode('');
    setDescription('');
    setSteps([emptyStep()]);
    setFormError('');
    setModalOpen(true);
  };

  const openEditDraftModal = (wf, draftVersion) => {
    setEditingWorkflow(wf);
    setEditingVersionId(draftVersion.workflowVersionId);
    setWorkflowName(wf.workflowName || '');
    setWorkflowCode(wf.workflowCode || '');
    setDescription(wf.description || '');
    setSteps(
      (draftVersion.steps || []).length > 0
        ? draftVersion.steps.map((s) => ({
            stepName: s.stepName || '',
            approverType: s.approverType || 'MANAGER',
            approverRoleId: s.approverRoleId ? String(s.approverRoleId) : '',
            approverUserId: s.approverUserId ? String(s.approverUserId) : '',
            approvalMode: s.approvalMode || 'ANY',
            dueHours: s.dueHours || 24
          }))
        : [emptyStep()]
    );
    setFormError('');
    setModalOpen(true);
  };

  const updateStep = (index, field, value) => {
    setSteps((prev) =>
      prev.map((s, idx) => (idx === index ? { ...s, [field]: value } : s))
    );
  };

  const addStep = () => setSteps((prev) => [...prev, emptyStep()]);

  const removeStep = (index) => {
    setSteps((prev) => (prev.length > 1 ? prev.filter((_, idx) => idx !== index) : prev));
  };

  const handleSave = async (e) => {
    e.preventDefault();
    setFormError('');
    setSubmitting(true);

    const payloadSteps = steps.map((s) => ({
      stepName: s.stepName.trim(),
      approverType: s.approverType,
      approverRoleId: s.approverType === 'ROLE' ? Number(s.approverRoleId || 0) : null,
      approverUserId: s.approverType === 'USER' ? Number(s.approverUserId || 0) : null,
      approvalMode: s.approvalMode,
      dueHours: Number(s.dueHours || 24)
    }));

    try {
      if (editingWorkflow) {
        await workflowsApi.update(editingWorkflow.workflowId, {
          workflowVersionId: editingVersionId,
          workflowName: workflowName.trim(),
          description: description.trim(),
          steps: payloadSteps
        });
        notifySuccess('Workflow draft updated');
      } else {
        await workflowsApi.create({
          workflowName: workflowName.trim(),
          workflowCode: workflowCode.trim().toUpperCase(),
          description: description.trim(),
          steps: payloadSteps
        });
        notifySuccess('Workflow created as DRAFT');
      }
      setModalOpen(false);
      fetchWorkflows();
    } catch (err) {
      const detail = err.errors && Object.keys(err.errors).length
        ? Object.values(err.errors).join(', ')
        : err.message;
      const msg = detail || 'Failed to save workflow';
      setFormError(msg);
      notifyError(msg);
    } finally {
      setSubmitting(false);
    }
  };

  const handlePublish = async (wf, version) => {
    const confirmed = await confirmAction({
      title: `Publish ${wf.workflowName} v${version.versionNumber}?`,
      text: 'Any previously published version will be archived.',
      confirmButtonText: 'Publish'
    });
    if (!confirmed) return;
    try {
      await workflowsApi.publishVersion(wf.workflowId, version.workflowVersionId);
      notifySuccess(`${wf.workflowName} v${version.versionNumber} published`);
      fetchWorkflows();
    } catch (err) {
      notifyError(err.message || 'Failed to publish version');
    }
  };

  const handleCreateDraft = async (wf) => {
    try {
      await workflowsApi.createVersion(wf.workflowId);
      notifySuccess(`New draft version created for ${wf.workflowName}`);
      fetchWorkflows();
    } catch (err) {
      notifyError(err.message || 'Failed to create draft version');
    }
  };

  const handleArchive = async (wf, version) => {
    const confirmed = await confirmAction({
      title: `Archive ${wf.workflowName} v${version.versionNumber}?`,
      text: 'Archived versions cannot receive new requests.',
      confirmButtonText: 'Archive'
    });
    if (!confirmed) return;
    try {
      await workflowsApi.archiveVersion(wf.workflowId, version.workflowVersionId);
      notifySuccess(`Version v${version.versionNumber} archived`);
      fetchWorkflows();
    } catch (err) {
      notifyError(err.message || 'Failed to archive version');
    }
  };

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Workflows</h1>
          <p className="page-subtitle">Configure versioned approval workflows and multi-level step routing.</p>
        </div>
        <div className="page-header-actions">
          <div className="toolbar-filter" style={{ minWidth: 220 }}>
            <MultiSelect
              options={WORKFLOW_STATUS_OPTIONS}
              value={selectedStatuses}
              onChange={setSelectedStatuses}
              placeholder="Filter by status..."
              ariaLabel="Filter workflows by status"
            />
          </div>
          {canCreate && (
            <button type="button" className="btn btn-primary" onClick={openCreateModal}>
              <Plus size={16} /> New Workflow
            </button>
          )}
        </div>
      </div>

      {error && (
        <div className="alert alert-error">
          <AlertCircle size={18} style={{ flexShrink: 0, marginTop: 1 }} />
          <span>{error}</span>
        </div>
      )}

      {loading ? (
        <div className="card">Loading workflows...</div>
      ) : filteredWorkflows.length === 0 ? (
        <div className="card">No workflows found.</div>
      ) : (
        <div style={{ display: 'grid', gap: 16 }}>
          {filteredWorkflows.map((wf) => {
            const versions = wf.versions || [];
            const hasDraft = versions.some((v) => v.versionStatus === 'DRAFT');
            return (
              <div key={wf.workflowId} className="card">
                <div className="card-header-row" style={{ marginBottom: 12 }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
                    <GitBranch size={18} color="var(--primary)" />
                    <span style={{ fontWeight: 700, fontSize: '1.05rem' }}>{wf.workflowName}</span>
                    <span className="badge badge-muted">{wf.workflowCode}</span>
                  </div>
                  {canUpdate && !hasDraft && (
                    <button
                      type="button"
                      className="btn btn-secondary btn-sm"
                      onClick={() => handleCreateDraft(wf)}
                    >
                      <Copy size={14} /> New Draft Version
                    </button>
                  )}
                </div>

                {wf.description && (
                  <p style={{ color: 'var(--text-muted)', fontSize: '0.9rem', marginBottom: 12 }}>
                    {wf.description}
                  </p>
                )}

                <div style={{ display: 'grid', gap: 10 }}>
                  {versions.map((ver) => (
                    <div
                      key={ver.workflowVersionId}
                      style={{
                        padding: 12,
                        border: '1px solid var(--border)',
                        borderRadius: 8,
                        background: 'var(--surface-muted)'
                      }}
                    >
                      <div className="card-header-row" style={{ marginBottom: 8 }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                          <span className="badge badge-info">v{ver.versionNumber}</span>
                          <StatusBadge status={ver.versionStatus} />
                        </div>
                        {canUpdate && (
                          <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                            {ver.versionStatus === 'DRAFT' && (
                              <>
                                <button
                                  type="button"
                                  className="btn btn-secondary btn-sm"
                                  onClick={() => openEditDraftModal(wf, ver)}
                                >
                                  <Edit3 size={14} /> Edit Draft
                                </button>
                                <button
                                  type="button"
                                  className="btn btn-success btn-sm"
                                  onClick={() => handlePublish(wf, ver)}
                                >
                                  <CheckCircle size={14} /> Publish
                                </button>
                              </>
                            )}
                            {ver.versionStatus !== 'ARCHIVED' && (
                              <button
                                type="button"
                                className="btn btn-secondary btn-sm"
                                onClick={() => handleArchive(wf, ver)}
                              >
                                <Archive size={14} /> Archive
                              </button>
                            )}
                          </div>
                        )}
                      </div>

                      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                        {(ver.steps || []).map((step) => (
                          <div
                            key={step.workflowStepId}
                            style={{
                              padding: '6px 10px',
                              background: 'var(--surface)',
                              border: '1px solid var(--border)',
                              borderRadius: 6,
                              fontSize: '0.82rem',
                              fontWeight: 500
                            }}
                          >
                            {step.stepOrder}. {step.stepName} ({step.approverType}
                            {step.approverRoleName ? `: ${step.approverRoleName}` : ''} • {step.approvalMode}
                            {step.dueHours ? ` • ${step.dueHours}h` : ''})
                          </div>
                        ))}
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            );
          })}
        </div>
      )}

      <Modal
        isOpen={modalOpen}
        onClose={() => setModalOpen(false)}
        title={editingWorkflow ? `Edit Draft — ${editingWorkflow.workflowName}` : 'New Approval Workflow'}
        footer={
          <>
            <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
              Cancel
            </button>
            <button type="submit" form="workflow-form" className="btn btn-primary" disabled={submitting}>
              {submitting ? 'Saving...' : editingWorkflow ? 'Save Draft' : 'Create Workflow'}
            </button>
          </>
        }
      >
        <form id="workflow-form" onSubmit={handleSave}>
          {formError && <div className="alert alert-error">{formError}</div>}

          <div className="form-row">
            <div className="form-group">
              <label className="form-label">Workflow Name</label>
              <input
                className="form-control"
                value={workflowName}
                onChange={(e) => setWorkflowName(e.target.value)}
                placeholder="e.g., Travel Expense Approval"
                required
              />
            </div>
            <div className="form-group">
              <label className="form-label">Workflow Code</label>
              <input
                className="form-control"
                value={workflowCode}
                onChange={(e) => setWorkflowCode(e.target.value)}
                placeholder="e.g., TRAVEL_EXP"
                disabled={Boolean(editingWorkflow)}
                required
              />
            </div>
          </div>

          <div className="form-group">
            <label className="form-label">Description</label>
            <textarea
              className="form-control"
              rows={2}
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="Optional workflow summary..."
            />
          </div>

          <div style={{ marginTop: 12, marginBottom: 8, display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span className="form-label" style={{ margin: 0 }}>Approval Steps</span>
            <button type="button" className="btn btn-secondary btn-sm" onClick={addStep}>
              <Plus size={14} /> Add Step
            </button>
          </div>

          <div style={{ display: 'grid', gap: 10 }}>
            {steps.map((step, idx) => (
              <div
                key={idx}
                style={{
                  padding: 10,
                  border: '1px solid var(--border)',
                  borderRadius: 8,
                  background: 'var(--surface-muted)'
                }}
              >
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
                  <strong style={{ fontSize: '0.85rem' }}>Step {idx + 1}</strong>
                  {steps.length > 1 && (
                    <button
                      type="button"
                      className="btn btn-danger btn-sm"
                      onClick={() => removeStep(idx)}
                      aria-label={`Remove step ${idx + 1}`}
                    >
                      <Trash2 size={13} />
                    </button>
                  )}
                </div>

                <div className="form-row">
                  <div className="form-group">
                    <label className="form-label">Step Name</label>
                    <input
                      className="form-control"
                      value={step.stepName}
                      onChange={(e) => updateStep(idx, 'stepName', e.target.value)}
                      placeholder="e.g., Manager Review"
                      required
                    />
                  </div>
                  <div className="form-group">
                    <label className="form-label">Approver Type</label>
                    <select
                      className="form-control"
                      value={step.approverType}
                      onChange={(e) => updateStep(idx, 'approverType', e.target.value)}
                    >
                      <option value="MANAGER">Reporting Manager</option>
                      <option value="ROLE">Role</option>
                      <option value="USER">Specific User ID</option>
                    </select>
                  </div>
                </div>

                <div className="form-row">
                  {step.approverType === 'ROLE' && (
                    <div className="form-group">
                      <label className="form-label">Role</label>
                      <select
                        className="form-control"
                        value={step.approverRoleId}
                        onChange={(e) => updateStep(idx, 'approverRoleId', e.target.value)}
                        required
                      >
                        <option value="">Select role...</option>
                        {roles.map((r) => (
                          <option key={r.roleId} value={r.roleId}>
                            {r.roleName}
                          </option>
                        ))}
                      </select>
                    </div>
                  )}
                  {step.approverType === 'USER' && (
                    <div className="form-group">
                      <label className="form-label">User ID</label>
                      <input
                        type="number"
                        className="form-control"
                        value={step.approverUserId}
                        onChange={(e) => updateStep(idx, 'approverUserId', e.target.value)}
                        placeholder="User ID"
                        required
                      />
                    </div>
                  )}
                  <div className="form-group">
                    <label className="form-label">Mode</label>
                    <select
                      className="form-control"
                      value={step.approvalMode}
                      onChange={(e) => updateStep(idx, 'approvalMode', e.target.value)}
                    >
                      <option value="ANY">ANY (First approval advances)</option>
                      <option value="ALL">ALL (All approvers required)</option>
                    </select>
                  </div>
                  <div className="form-group">
                    <label className="form-label">SLA (Hours)</label>
                    <input
                      type="number"
                      min={1}
                      className="form-control"
                      value={step.dueHours}
                      onChange={(e) => updateStep(idx, 'dueHours', e.target.value)}
                    />
                  </div>
                </div>
              </div>
            ))}
          </div>
        </form>
      </Modal>
    </div>
  );
}
