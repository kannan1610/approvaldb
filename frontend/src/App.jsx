import React from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { Toaster } from 'react-hot-toast';
import { AuthProvider } from './context/AuthContext';
import ProtectedRoute from './components/ProtectedRoute';
import Layout from './components/Layout';
import LoginPage from './pages/LoginPage';
import DashboardPage from './pages/DashboardPage';
import UsersPage from './pages/UsersPage';
import RequestsPage from './pages/RequestsPage';
import ApprovalsPage from './pages/ApprovalsPage';
import WorkflowsPage from './pages/WorkflowsPage';
import ReportsPage from './pages/ReportsPage';
import InactiveUsersPage from './pages/InactiveUsersPage';

export default function App() {
  return (
    <AuthProvider>
      <Toaster
        position="top-right"
        toastOptions={{
          duration: 3500,,
          style: {
            borderRadius: '10px',
            background: '#0f172a',
            color: '#f8fafc',
            fontSize: '0.875rem',
            padding: '10px 14px',
            boxShadow: '0 10px 25px rgba(15, 23, 42, 0.2)'
          },
          success: {
            iconTheme: { primary: '#22c55e', secondary: '#0f172a' }
          },
          error: {
            iconTheme: { primary: '#ef4444', secondary: '#0f172a' }
          }
        }}
      />
      <BrowserRouter>
        <Routes>
          <Route path="/login" element={<LoginPage />} />

          <Route
            path="/"
            element={
              <ProtectedRoute>
                <Layout />
              </ProtectedRoute>
            }
          >
            <Route index element={<DashboardPage />} />
            <Route path="requests" element={<RequestsPage />} />
            <Route path="approvals" element={<ApprovalsPage />} />
            <Route path="workflows" element={<WorkflowsPage />} />
            <Route
              path="users"
              element={
                <ProtectedRoute permission="USER_VIEW">
                  <UsersPage />
                </ProtectedRoute>
              }
            />
            <Route path="reports" element={<ReportsPage />} />
            <Route
              path="inactive-users"
              element={
                <ProtectedRoute permission="USER_VIEW">
                  <InactiveUsersPage />
                </ProtectedRoute>
              }
            />
          </Route>

          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  );
}
