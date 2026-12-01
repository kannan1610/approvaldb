import React, { useEffect, useState } from 'react';
import { NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import {
  LayoutDashboard,
  FileText,
  CheckSquare,
  GitBranch,
  Users,
  UserMinus,
  BarChart3,
  LogOut,
  ShieldCheck,
  Activity,
  Menu,
  X
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { authApi } from '../api/auth';
import { notifyInfo } from '../utils/toast';

export default function Layout() {
  const { user, logout, hasPermission } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const [apiHealthy, setApiHealthy] = useState(true);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  useEffect(() => {
    authApi
      .health()
      .then(() => setApiHealthy(true))
      .catch(() => setApiHealthy(false));
  }, []);

  // Close mobile/tablet drawer on route change
  useEffect(() => {
    setMobileMenuOpen(false);
  }, [location.pathname]);

  const handleLogout = async () => {
    await logout();
    notifyInfo('Signed out');
    navigate('/login');
  };

  const initials = `${user?.firstName?.[0] || 'U'}${user?.lastName?.[0] || ''}`.toUpperCase();

  return (
    <div className="app-shell">
      {mobileMenuOpen && (
        <div
          className="sidebar-backdrop"
          onClick={() => setMobileMenuOpen(false)}
          aria-hidden="true"
        />
      )}

      <aside className={`sidebar${mobileMenuOpen ? ' open' : ''}`} aria-label="Main navigation">
        <div className="sidebar-header">
          <div className="sidebar-brand">
            <ShieldCheck size={22} color="#60a5fa" />
            <span>FlowApprove</span>
          </div>
          <button
            type="button"
            className="sidebar-close-btn"
            onClick={() => setMobileMenuOpen(false)}
            aria-label="Close navigation menu"
          >
            <X size={18} />
          </button>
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

          {hasPermission('USER_VIEW') && (
            <NavLink to="/inactive-users" className={({ isActive }) => `nav-link${isActive ? ' active' : ''}`}>
              <UserMinus size={18} />
              <span>Inactive Users</span>
            </NavLink>
          )}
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
          <div className="topbar-left">
            <button
              type="button"
              className="menu-toggle-btn"
              onClick={() => setMobileMenuOpen((prev) => !prev)}
              aria-label="Toggle navigation menu"
              aria-expanded={mobileMenuOpen}
            >
              <Menu size={20} />
            </button>
            <div className="topbar-brand-mobile">
              <ShieldCheck size={18} color="var(--primary)" />
              <span>FlowApprove</span>
            </div>
            <div className="topbar-title">Workflow Approval Management System</div>
          </div>

          <div className="topbar-right">
            <div className="topbar-roles">
              {(user?.roles || []).map((role) => (
                <span key={role} className="badge badge-info">
                  {role}
                </span>
              ))}
            </div>

            <div className="user-chip">
              <div className="user-avatar">{initials}</div>
              <div className="user-meta">
                <div className="user-name">
                  {user?.firstName} {user?.lastName}
                </div>
                <div className="user-email">{user?.email}</div>
              </div>
            </div>

            <button type="button" className="btn btn-secondary btn-sm logout-btn" onClick={handleLogout}>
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
