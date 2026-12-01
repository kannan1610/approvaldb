import React, { useCallback, useEffect, useState } from 'react';
import { Plus, Search, Edit2, Shield, UserX, AlertCircle } from 'lucide-react';
import { usersApi } from '../api/users';
import { useAuth } from '../context/AuthContext';
import Modal from '../components/Modal';
import StatusBadge from '../components/StatusBadge';

const AVAILABLE_ROLES = [
  { roleId: 1, roleName: 'Admin' },
  { roleId: 2, roleName: 'Employee' },
  { roleId: 3, roleName: 'Manager' },
  { roleId: 4, roleName: 'HR' },
  { roleId: 5, roleName: 'Finance' }
];

export default function UsersPage() {
  const { user: currentUser, hasPermission } = useAuth();
  const [users, setUsers] = useState([]);
  const [pagination, setPagination] = useState({ page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  // Create/Edit Modal
  const [formOpen, setFormOpen] = useState(false);
  const [editingUser, setEditingUser] = useState(null);
  const [formData, setFormData] = useState({
    firstName: '',
    lastName: '',
    email: '',
    password: '',
    employeeCode: '',
    phoneNumber: '',
    address: '',
    pincode: '',
    departmentId: '1',
    isActive: true,
    roleIds: [2]
  });
  const [formError, setFormError] = useState('');
  const [saving, setSaving] = useState(false);

  // Roles Modal
  const [rolesOpen, setRolesOpen] = useState(false);
  const [roleTargetUser, setRoleTargetUser] = useState(null);
  const [selectedRoleIds, setSelectedRoleIds] = useState([]);

  const fetchUsers = useCallback(async (page = 1) => {
    setLoading(true);
    setError('');
    try {
      const res = await usersApi.list({
        page,
        limit: 10,
        search: search.trim(),
        isActive: statusFilter
      });
      setUsers(res.data || []);
      setPagination(res.pagination || { page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
    } catch (err) {
      setError(err.message || 'Failed to load users');
    } finally {
      setLoading(false);
    }
  }, [search, statusFilter]);

  useEffect(() => {
    fetchUsers(1);
  }, [fetchUsers]);

  const openCreateModal = () => {
    setEditingUser(null);
    setFormData({
      firstName: '',
      lastName: '',
      email: '',
      password: '',
      employeeCode: '',
      phoneNumber: '',
      departmentId: '1',
      isActive: true,
      roleIds: [2]
    });
    setFormError('');
    setFormOpen(true);
  };

  const openEditModal = async (u) => {
    setEditingUser(u);
    setFormData({
      firstName: u.firstName || '',
      lastName: u.lastName || '',
      email: u.email || '',
      password: '',
      employeeCode: u.employeeCode || '',
      phoneNumber: u.phoneNumber || '',
      address: u.address || '',
      pincode: u.pincode || '',
      departmentId: u.departmentId ? String(u.departmentId) : '',
      isActive: Boolean(u.isActive),
      roleIds: []
    });
    setFormError('');
    setFormOpen(true);
  };

  const openRolesModal = async (u) => {
    setFormError('');
    try {
      const res = await usersApi.get(u.userId);
      const userDetail = res.data;
      setRoleTargetUser(userDetail);
      setSelectedRoleIds((userDetail.roles || []).map((r) => r.roleId));
      setRolesOpen(true);
    } catch (err) {
      setError(err.message || 'Failed to load user roles');
    }
  };

  const handleSaveUser = async (e) => {
    e.preventDefault();
    setFormError('');

    const requiredChecks = [
      ['First Name', formData.firstName],
      ['Last Name', formData.lastName],
      ['Employee Code', formData.employeeCode],
      ['Phone Number', formData.phoneNumber],
      ['Address', formData.address],
      ['Pincode', formData.pincode]
    ];
    if (!editingUser) {
      requiredChecks.push(['Email Address', formData.email], ['Password', formData.password]);
    }
    const missing = requiredChecks.filter(([, val]) => !String(val || '').trim()).map(([label]) => label);
    if (missing.length > 0) {
      setFormError(`Please fill in all required fields: ${missing.join(', ')}`);
      return;
    }

    setSaving(true);

    try {
      if (editingUser) {
        await usersApi.update(editingUser.userId, {
          firstName: formData.firstName,
          lastName: formData.lastName,
          employeeCode: formData.employeeCode,
          phoneNumber: formData.phoneNumber,
          address: formData.address,
          pincode: formData.pincode,
          departmentId: formData.departmentId ? Number(formData.departmentId) : null,
          isActive: formData.isActive
        });
        setNotice(`Updated user ${formData.firstName} ${formData.lastName}`);
      } else {
        await usersApi.create({
          firstName: formData.firstName,
          lastName: formData.lastName,
          email: formData.email,
          password: formData.password,
          employeeCode: formData.employeeCode,
          phoneNumber: formData.phoneNumber,
          address: formData.address,
          pincode: formData.pincode,
          departmentId: formData.departmentId ? Number(formData.departmentId) : null,
          roleIds: formData.roleIds
        });
        setNotice(`Created user ${formData.email}`);
      }
      setFormOpen(false);
      fetchUsers(pagination.page);
    } catch (err) {
      const detail = err.errors && Object.keys(err.errors).length
        ? Object.values(err.errors).join(', ')
        : err.message;
      setFormError(detail || 'Failed to save user');
    } finally {
      setSaving(false);
    }
  };

  const handleSaveRoles = async () => {
    if (!roleTargetUser) return;
    if (selectedRoleIds.length === 0) {
      setFormError('Select at least one role');
      return;
    }

    setSaving(true);
    setFormError('');
    try {
      await usersApi.assignRoles(roleTargetUser.userId, selectedRoleIds);
      setNotice(`Updated roles for ${roleTargetUser.firstName}`);
      setRolesOpen(false);
      fetchUsers(pagination.page);
    } catch (err) {
      setFormError(err.message || 'Failed to assign roles');
    } finally {
      setSaving(false);
    }
  };

  const handleDeactivate = async (u) => {
    if (!window.confirm(`Deactivate user ${u.email}?`)) return;
    setError('');
    try {
      await usersApi.deactivate(u.userId);
      setNotice(`Deactivated ${u.email}`);
      fetchUsers(pagination.page);
    } catch (err) {
      setError(err.message || 'Failed to deactivate user');
    }
  };

  const toggleRole = (roleId) => {
    setSelectedRoleIds((prev) =>
      prev.includes(roleId) ? prev.filter((id) => id !== roleId) : [...prev, roleId]
    );
  };

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Users & Roles</h1>
          <p className="page-subtitle">Manage organization users, account status, and RBAC role assignments.</p>
        </div>
        {hasPermission('USER_CREATE') && (
          <button type="button" className="btn btn-primary" onClick={openCreateModal}>
            <Plus size={16} />
            <span>New User</span>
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
          <AlertCircle size={18} />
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
              placeholder="Search name, email, employee code..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
          </div>

          <select
            className="form-control"
            style={{ width: 160 }}
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
          >
            <option value="">All Statuses</option>
            <option value="true">Active</option>
            <option value="false">Inactive</option>
          </select>
        </div>

        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Employee</th>
                <th>Email</th>
                <th>Code</th>
                <th>Department</th>
                <th>Address</th>
                <th>Pincode</th>
                <th>Status</th>
                <th style={{ textAlign: 'right' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={8} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 28 }}>
                    Loading users...
                  </td>
                </tr>
              ) : users.length === 0 ? (
                <tr>
                  <td colSpan={8} style={{ textAlign: 'center', color: 'var(--text-muted)', padding: 28 }}>
                    No users found.
                  </td>
                </tr>
              ) : (
                users.map((u) => (
                  <tr key={u.userId}>
                    <td style={{ fontWeight: 600 }}>
                      {u.firstName} {u.lastName}
                    </td>
                    <td>{u.email}</td>
                    <td>{u.employeeCode || '—'}</td>
                    <td>{u.departmentName || '—'}</td>
                    <td>{u.address || '—'}</td>
                    <td>{u.pincode || '—'}</td>
                    <td>
                      <StatusBadge status={u.isActive ? 'ACTIVE' : 'INACTIVE'} />
                    </td>
                    <td style={{ textAlign: 'right' }}>
                      <div style={{ display: 'inline-flex', gap: 6 }}>
                        {hasPermission('USER_UPDATE') && (
                          <>
                            <button
                              type="button"
                              className="btn btn-secondary btn-sm"
                              onClick={() => openEditModal(u)}
                              title="Edit user"
                            >
                              <Edit2 size={14} />
                            </button>
                            <button
                              type="button"
                              className="btn btn-secondary btn-sm"
                              onClick={() => openRolesModal(u)}
                              title="Assign roles"
                            >
                              <Shield size={14} />
                            </button>
                            {u.isActive && u.userId !== currentUser?.userId && (
                              <button
                                type="button"
                                className="btn btn-danger btn-sm"
                                onClick={() => handleDeactivate(u)}
                                title="Deactivate user"
                              >
                                <UserX size={14} />
                              </button>
                            )}
                          </>
                        )}
                      </div>
                    </td>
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
              onClick={() => fetchUsers(pagination.page - 1)}
            >
              Previous
            </button>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              disabled={pagination.page >= pagination.totalPages}
              onClick={() => fetchUsers(pagination.page + 1)}
            >
              Next
            </button>
          </div>
        </div>
      </div>

      {/* Create / Edit User Modal */}
      <Modal
        isOpen={formOpen}
        onClose={() => setFormOpen(false)}
        title={editingUser ? 'Edit User' : 'Create New User'}
        footer={
          <>
            <button type="button" className="btn btn-secondary" onClick={() => setFormOpen(false)}>
              Cancel
            </button>
            <button type="submit" form="user-form" className="btn btn-primary" disabled={saving}>
              {saving ? 'Saving...' : editingUser ? 'Save Changes' : 'Create User'}
            </button>
          </>
        }
      >
        {formError && <div className="alert alert-error">{formError}</div>}
        <form id="user-form" onSubmit={handleSaveUser}>
          <div className="form-row">
            <div className="form-group">
              <label className="form-label">First Name</label>
              <input
                className="form-control"
                value={formData.firstName}
                onChange={(e) => setFormData({ ...formData, firstName: e.target.value })}
                required
              />
            </div>
            <div className="form-group">
              <label className="form-label">Last Name</label>
              <input
                className="form-control"
                value={formData.lastName}
                onChange={(e) => setFormData({ ...formData, lastName: e.target.value })}
                required
              />
            </div>
          </div>

          {!editingUser && (
            <>
              <div className="form-group">
                <label className="form-label">Email Address</label>
                <input
                  type="email"
                  className="form-control"
                  value={formData.email}
                  onChange={(e) => setFormData({ ...formData, email: e.target.value })}
                  required
                />
              </div>
              <div className="form-group">
                <label className="form-label">Password (min 8 chars)</label>
                <input
                  type="password"
                  className="form-control"
                  value={formData.password}
                  onChange={(e) => setFormData({ ...formData, password: e.target.value })}
                  minLength={8}
                  required
                />
              </div>
            </>
          )}

          <div className="form-row">
            <div className="form-group">
              <label className="form-label">Employee Code</label>
              <input
                className="form-control"
                value={formData.employeeCode}
                onChange={(e) => setFormData({ ...formData, employeeCode: e.target.value })}
                placeholder="EMP-0002"
                required
              />
            </div>
            <div className="form-group">
              <label className="form-label">Phone Number</label>
              <input
                className="form-control"
                value={formData.phoneNumber}
                onChange={(e) => setFormData({ ...formData, phoneNumber: e.target.value })}
                required
              />
            </div>
          </div>

          <div className="form-row">
            <div className="form-group">
              <label className="form-label">Address</label>
              <input
                className="form-control"
                value={formData.address}
                onChange={(e) => setFormData({ ...formData, address: e.target.value })}
                placeholder="Enter street address"
                required
              />
            </div>
            <div className="form-group">
              <label className="form-label">Pincode</label>
              <input
                className="form-control"
                value={formData.pincode}
                onChange={(e) => setFormData({ ...formData, pincode: e.target.value })}
                placeholder="e.g., 600001"
                required
              />
            </div>
          </div>

          {editingUser && (
            <div className="form-group">
              <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: '0.9rem', fontWeight: 500 }}>
                <input
                  type="checkbox"
                  checked={formData.isActive}
                  onChange={(e) => setFormData({ ...formData, isActive: e.target.checked })}
                />
                Account Active
              </label>
            </div>
          )}
        </form>
      </Modal>

      {/* Assign Roles Modal */}
      <Modal
        isOpen={rolesOpen}
        onClose={() => setRolesOpen(false)}
        title={`Assign Roles — ${roleTargetUser?.firstName || ''}`}
        footer={
          <>
            <button type="button" className="btn btn-secondary" onClick={() => setRolesOpen(false)}>
              Cancel
            </button>
            <button type="button" className="btn btn-primary" onClick={handleSaveRoles} disabled={saving}>
              {saving ? 'Updating...' : 'Save Roles'}
            </button>
          </>
        }
      >
        {formError && <div className="alert alert-error">{formError}</div>}
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          {AVAILABLE_ROLES.map((role) => (
            <label
              key={role.roleId}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: 10,
                padding: '10px 12px',
                border: '1px solid var(--border)',
                borderRadius: 8,
                cursor: 'pointer'
              }}
            >
              <input
                type="checkbox"
                checked={selectedRoleIds.includes(role.roleId)}
                onChange={() => toggleRole(role.roleId)}
              />
              <span style={{ fontWeight: 600 }}>{role.roleName}</span>
            </label>
          ))}
        </div>
      </Modal>
    </div>
  );
}
