import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { Plus, Search, Edit2, Shield, UserX, AlertCircle } from 'lucide-react';
import { usersApi } from '../api/users';
import { useAuth } from '../context/AuthContext';
import Modal from '../components/Modal';
import StatusBadge from '../components/StatusBadge';
import DataTable from '../components/DataTable';
import MultiSelect from '../components/MultiSelect';
import { confirmAction } from '../utils/swal';
import { notifyError, notifySuccess } from '../utils/toast';

const AVAILABLE_ROLES = [
  { roleId: 1, roleName: 'Admin' },
  { roleId: 2, roleName: 'Employee' },
  { roleId: 3, roleName: 'Manager' },
  { roleId: 4, roleName: 'HR' },
  { roleId: 5, roleName: 'Finance' }
];

const ROLE_OPTIONS = AVAILABLE_ROLES.map((r) => ({
  value: r.roleId,
  label: r.roleName
}));

export default function UsersPage() {
  const { user: currentUser, hasPermission, hasRole } = useAuth();
  const isAdmin = hasRole('Admin');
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
      const msg = err.message || 'Failed to load users';
      setError(msg);
      notifyError(msg);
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
      address: '',
      pincode: '',
      departmentId: '1',
      isActive: true,
      roleIds: [2]
    });
    setFormError('');
    setFormOpen(true);
  };

  const openEditModal = useCallback(async (u) => {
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
  }, []);

  const openRolesModal = useCallback(async (u) => {
    setFormError('');
    try {
      const res = await usersApi.get(u.userId);
      const userDetail = res.data;
      setRoleTargetUser(userDetail);
      setSelectedRoleIds((userDetail.roles || []).map((r) => r.roleId));
      setRolesOpen(true);
    } catch (err) {
      const msg = err.message || 'Failed to load user roles';
      setError(msg);
      notifyError(msg);
    }
  }, []);

  const handleSaveUser = async (e) => {
    e.preventDefault();
    setFormError('');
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
        const msg = `Updated user ${formData.firstName} ${formData.lastName}`;
        setNotice(msg);
        notifySuccess(msg);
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
          roleIds: formData.roleIds.length > 0 ? formData.roleIds : [2]
        });
        const msg = `Created user ${formData.email}`;
        setNotice(msg);
        notifySuccess(msg);
      }
      setFormOpen(false);
      fetchUsers(pagination.page);
    } catch (err) {
      const detail = err.errors && Object.keys(err.errors).length
        ? Object.values(err.errors).join(', ')
        : err.message;
      const msg = detail || 'Failed to save user';
      setFormError(msg);
      notifyError(msg);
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
      const msg = `Updated roles for ${roleTargetUser.firstName}`;
      setNotice(msg);
      notifySuccess(msg);
      setRolesOpen(false);
      fetchUsers(pagination.page);
    } catch (err) {
      const msg = err.message || 'Failed to assign roles';
      setFormError(msg);
      notifyError(msg);
    } finally {
      setSaving(false);
    }
  };

  const handleDeactivate = useCallback(async (u) => {
    const confirmed = await confirmAction({
      title: `Deactivate ${u.firstName} ${u.lastName}?`,
      text: `User ${u.email} will lose access until reactivated.`,
      confirmText: 'Deactivate',
      cancelText: 'Cancel',
      icon: 'warning',
      confirmVariant: 'danger'
    });
    if (!confirmed) return;

    setError('');
    try {
      await usersApi.deactivate(u.userId);
      const msg = `Deactivated ${u.email}`;
      setNotice(msg);
      notifySuccess(msg);
      fetchUsers(pagination.page);
    } catch (err) {
      const msg = err.message || 'Failed to deactivate user';
      setError(msg);
      notifyError(msg);
    }
  }, [fetchUsers, pagination.page]);

  const columns = useMemo(
    () => [
      {
        id: 'fullName',
        header: 'Employee',
        accessorFn: (row) => `${row.firstName || ''} ${row.lastName || ''}`.trim(),
        cell: (info) => <span style={{ fontWeight: 600 }}>{info.getValue()}</span>
      },
      {
        accessorKey: 'email',
        header: 'Email'
      },
      {
        accessorKey: 'employeeCode',
        header: 'Code',
        cell: (info) => info.getValue() || '—'
      },
      {
        accessorKey: 'departmentName',
        header: 'Department',
        cell: (info) => info.getValue() || '—'
      },
      {
        accessorKey: 'isActive',
        header: 'Status',
        cell: (info) => <StatusBadge status={info.getValue() ? 'ACTIVE' : 'INACTIVE'} />
      },
      {
        id: 'actions',
        header: 'Actions',
        enableSorting: false,
        meta: { align: 'right' },
        cell: ({ row }) => {
          const u = row.original;
          return (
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
                  {isAdmin && u.isActive && u.userId !== currentUser?.userId && (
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
          );
        }
      }
    ],
    [currentUser?.userId, handleDeactivate, hasPermission, isAdmin, openEditModal, openRolesModal]
  );

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Users & Roles</h1>
          <p className="page-subtitle">Manage organization users, account status, and RBAC role assignments.</p>
        </div>
        {hasPermission('USER_CREATE') && (
          <div className="page-header-actions">
            <button type="button" className="btn btn-primary" onClick={openCreateModal}>
              <Plus size={16} />
              <span>New User</span>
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
          <AlertCircle size={18} />
          <span>{error}</span>
        </div>
      )}

      <div className="card">
        <DataTable
          columns={columns}
          data={users}
          loading={loading}
          loadingMessage="Loading users..."
          emptyMessage="No users found."
          pagination={pagination}
          onPageChange={fetchUsers}
          getRowId={(row) => String(row.userId)}
          toolbar={
            <div className="toolbar">
              <div className="toolbar-search">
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
                style={{ width: 170 }}
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value)}
              >
                <option value="">All Statuses</option>
                <option value="true">Active</option>
                <option value="false">Inactive</option>
              </select>
            </div>
          }
        />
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
                name="firstName"
                className="form-control"
                value={formData.firstName}
                onChange={(e) => setFormData({ ...formData, firstName: e.target.value })}
                required
              />
            </div>
            <div className="form-group">
              <label className="form-label">Last Name</label>
              <input
                name="lastName"
                className="form-control"
                value={formData.lastName}
                onChange={(e) => setFormData({ ...formData, lastName: e.target.value })}
              />
            </div>
          </div>

          {!editingUser && (
            <>
              <div className="form-group">
                <label className="form-label">Email Address</label>
                <input
                  type="email"
                  name="email"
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
                  name="password"
                  className="form-control"
                  value={formData.password}
                  onChange={(e) => setFormData({ ...formData, password: e.target.value })}
                  minLength={8}
                  required
                />
              </div>
              <div className="form-group">
                <label className="form-label">Roles</label>
                <MultiSelect
                  options={ROLE_OPTIONS}
                  value={formData.roleIds}
                  onChange={(roleIds) => setFormData({ ...formData, roleIds })}
                  placeholder="Select roles..."
                  ariaLabel="Assign initial roles"
                />
              </div>
            </>
          )}

          <div className="form-row">
            <div className="form-group">
              <label className="form-label">Employee Code</label>
              <input
                name="employeeCode"
                className="form-control"
                value={formData.employeeCode}
                onChange={(e) => setFormData({ ...formData, employeeCode: e.target.value })}
                placeholder="EMP-0002"
              />
            </div>
            <div className="form-group">
              <label className="form-label">Phone Number</label>
              <input
                name="phoneNumber"
                className="form-control"
                value={formData.phoneNumber}
                onChange={(e) => setFormData({ ...formData, phoneNumber: e.target.value })}
              />
            </div>
          </div>

          <div className="form-row">
            <div className="form-group">
              <label className="form-label">Address</label>
              <input
                name="address"
                className="form-control"
                value={formData.address}
                onChange={(e) => setFormData({ ...formData, address: e.target.value })}
                maxLength={500}
                placeholder="Street, city, state"
              />
            </div>
            <div className="form-group">
              <label className="form-label">Pincode</label>
              <input
                name="pincode"
                className="form-control"
                value={formData.pincode}
                onChange={(e) => setFormData({ ...formData, pincode: e.target.value })}
                maxLength={20}
                placeholder="e.g. 560001"
              />
            </div>
          </div>

          {editingUser && (
            <div className="form-group">
              <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: '0.9rem', fontWeight: 500 }}>
                <input
                  type="checkbox"
                  name="isActive"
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
        <div className="form-group">
          <label className="form-label">Select Roles</label>
          <MultiSelect
            options={ROLE_OPTIONS}
            value={selectedRoleIds}
            onChange={setSelectedRoleIds}
            placeholder="Select one or more roles..."
            ariaLabel="Assign user roles"
          />
        </div>
      </Modal>
    </div>
  );
}
