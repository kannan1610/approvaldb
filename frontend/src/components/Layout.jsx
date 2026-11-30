import React, { useEffect, useState } from 'react';
import { NavLink, Outlet, useNavigate } from 'react-router-dom';
import {
  LayoutDashboard,
  FileText,
  CheckSquare,
  GitBranch,
  Users,
  BarChart3,
  LogOut,
  ShieldCheck,
  Activity
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { authApi } from '../api/auth';

export default function Layout() {
  const { user, logout, hasPermission } = useAuth();
  const navigate = useNavigate();
  const [apiHealthy, setApiHealthy] = useState(true);

  useEffect(() => {
    authApi
      .health()
      .then(() => setApiHealthy(true))
      .catch(() => setApiHealthy(false));
  }, []);

  const handleLogout = async () => {
    await logout();
    navigate('/login');
  };

  const initials = `${user?.firstName?.[0] || 'U'}${user?.lastName?.[0] || ''}`.toUpperCase();

  return (
    <div className="app-shell">
      <aside className="sidebar">
        <div className="sidebar-header">
          <ShieldCheck size={22} color="#60a5fa" />
          <span>FlowApprove</span>
        </div>

        <nav className="sidebar-nav">
          <NavLink to="/" end className={({ isActive }) => `nav-link${isActive ? ' active' : ''}`}>
            <LayoutDashboard size={18} />
            <span>Dashboard</span>
          </NavLink>

          <NavLink to="/requests" className={({ isActive }) => `nav-link${isActive ? ' active' : ''}`}>
            <FileText size={18} />
            <span>Requests</span>
          </NavLink>

          <NavLink to="/approvals" className={({ isActive }) => `nav-link${isActive ? ' active' : ''}`}>
            <CheckSquare size={18} />
            <span>Approvals</span>
          </NavLink>

          <NavLink to="/workflows" className={({ isActive }) => `nav-link${isActive ? ' active' : ''}`}>
            <GitBranch size={18} />
            <span>Workflows</span>
          </NavLink>

          {hasPermission('USER_VIEW') && (
            <NavLink to="/users" className={({ isActive }) => `nav-link${isActive ? ' active' : ''}`}>
              <Users size={18} />
              <span>Users & Roles</span>
            </NavLink>
          )}

          <NavLink to="/reports" className={({ isActive }) => `nav-link${isActive ? ' active' : ''}`}>
            <BarChart3 size={18} />
            <span>Reports & Audit</span>
          </NavLink>
        </nav>

        <div className="sidebar-footer">
          <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
            <Activity size={14} color={apiHealthy ? '#4ade80' : '#f87171'} />
            <span>API: {apiHealthy ? 'Connected' : 'Unreachable'}</span>
          </div>
        </div>
      </aside>

      <div className="main-area">
        <header className="topbar">
          <div style={{ fontSize: '0.9rem', color: 'var(--text-muted)', fontWeight: 500 }}>
            Workflow Approval Management System
          </div>

          <div className="topbar-right">
            <div style={{ display: 'flex', gap: 6 }}>
              {(user?.roles || []).map((role) => (
                <span key={role} className="badge badge-info">
                  {role}
                </span>
              ))}
            </div>

            <div className="user-chip">
              <div className="user-avatar">{initials}</div>
              <div>
                <div style={{ fontSize: '0.875rem', fontWeight: 600 }}>
                  {user?.firstName} {user?.lastName}
                </div>
                <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>{user?.email}</div>
              </div>
            </div>

            <button type="button" className="btn btn-secondary btn-sm" onClick={handleLogout}>
              <LogOut size={15} />
              <span>Logout</span>
            </button>
          </div>
        </header>

        <main className="page-content">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
