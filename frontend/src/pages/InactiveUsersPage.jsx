import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { Search, Trash2, AlertCircle } from 'lucide-react';
import { usersApi } from '../api/users';
import { useAuth } from '../context/AuthContext';
import StatusBadge from '../components/StatusBadge';
import DataTable from '../components/DataTable';
import { notifyError, notifySuccess } from '../utils/toast';

export default function InactiveUsersPage() {
  const { user: currentUser, hasPermission, hasRole } = useAuth();
  const isAdmin = hasRole('Admin');
  const [users, setUsers] = useState([]);
  const [pagination, setPagination] = useState({ page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(true);
  const [deletingId, setDeletingId] = useState(null);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  const fetchInactiveUsers = useCallback(async (page = 1) => {
    setLoading(true);
    setError('');
    try {
      const res = await usersApi.listInactive({
        page,
        limit: 10,
        search: search.trim()
      });
      setUsers(res.data || []);
      setPagination(res.pagination || { page: 1, limit: 10, totalRecords: 0, totalPages: 0 });
    } catch (err) {
      const msg = err.message || 'Failed to load inactive users';
      setError(msg);
      notifyError(msg);
    } finally {
      setLoading(false);
    }
  }, [search]);

  useEffect(() => {
    fetchInactiveUsers(1);
  }, [fetchInactiveUsers]);

  const handleHardDelete = useCallback(async (u) => {
    setError('');
    setNotice('');
    setDeletingId(u.userId);
    try {
      await usersApi.hardDelete(u.userId);
      const msg = `Permanently deleted ${u.email}`;
      setNotice(msg);
      notifySuccess(msg);
      const nextPage = users.length === 1 && pagination.page > 1 ? pagination.page - 1 : pagination.page;
      fetchInactiveUsers(nextPage);
    } catch (err) {
      const msg = err.message || 'Failed to delete user';
      setError(msg);
      notifyError(msg);
    } finally {
      setDeletingId(null);
    }
  }, [fetchInactiveUsers, pagination.page, users.length]);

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
        cell: () => <StatusBadge status="INACTIVE" />
      },
      {
        id: 'actions',
        header: 'Actions',
        enableSorting: false,
        meta: { align: 'right' },
        cell: ({ row }) => {
          const u = row.original;
          if (!isAdmin || !hasPermission('USER_UPDATE') || u.userId === currentUser?.userId) {
            return null;
          }
          const isDeleting = deletingId === u.userId;
          return (
            <button
              type="button"
              className="btn btn-danger btn-sm"
              onClick={() => handleHardDelete(u)}
              disabled={isDeleting}
              title="Permanently delete user"
            >
              <Trash2 size={14} />
              <span>{isDeleting ? 'Deleting...' : 'Delete'}</span>
            </button>
          );
        }
      }
    ],
    [currentUser?.userId, deletingId, handleHardDelete, hasPermission, isAdmin]
  );

  return (
    <div>
      <div className="page-header">
        <div>
          <h1 className="page-title">Inactive Users</h1>
          <p className="page-subtitle">View deactivated user accounts and permanently delete them.</p>
        </div>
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
          loadingMessage="Loading inactive users..."
          emptyMessage="No inactive users found."
          pagination={pagination}
          onPageChange={fetchInactiveUsers}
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
            </div>
          }
        />
      </div>
    </div>
  );
}
