import { apiRequest } from './client';

export const approvalsApi = {
  pending: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.page) qs.set('page', params.page);
    if (params.limit) qs.set('limit', params.limit);
    const query = qs.toString();
    return apiRequest(`/api/v1/approvals/pending${query ? `?${query}` : ''}`);
  },
  completed: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.page) qs.set('page', params.page);
    if (params.limit) qs.set('limit', params.limit);
    const query = qs.toString();
    return apiRequest(`/api/v1/approvals/completed${query ? `?${query}` : ''}`);
  },
  approve: (id, comments = '') =>
    apiRequest(`/api/v1/approvals/${id}/approve`, {
      method: 'POST',
      body: { comments }
    }),
  reject: (id, comments = '') =>
    apiRequest(`/api/v1/approvals/${id}/reject`, {
      method: 'POST',
      body: { comments }
    }),
  returnRequest: (id, comments = '') =>
    apiRequest(`/api/v1/approvals/${id}/return`, {
      method: 'POST',
      body: { comments }
    }),
  bulkAction: (approvalTaskIds, action, comments = '') =>
    apiRequest('/api/v1/approvals/bulk-action', {
      method: 'POST',
      body: { approvalTaskIds, action, comments }
    })
};
