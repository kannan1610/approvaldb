import React from 'react';

const VARIANT_MAP = {
  APPROVED: 'badge-success',
  PUBLISHED: 'badge-success',
  ACTIVE: 'badge-success',
  PENDING: 'badge-warning',
  DRAFT: 'badge-info',
  RETURNED: 'badge-info',
  REJECTED: 'badge-danger',
  CANCELLED: 'badge-muted',
  ARCHIVED: 'badge-muted',
  INACTIVE: 'badge-danger'
};

export default function StatusBadge({ status }) {
  const key = String(status || '').toUpperCase();
  const cls = VARIANT_MAP[key] || 'badge-muted';
  return <span className={`badge ${cls}`}>{status}</span>;
}
