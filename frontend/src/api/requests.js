import { apiRequest } from './client';

export const requestsApi = {
  listPublishedWorkflows: () => apiRequest('/api/v1/workflows/published'),
  list: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.page) qs.set('page', params.page);
    if (params.limit) qs.set('limit', params.limit);
    if (params.status) qs.set('status', params.status);
    if (params.search) qs.set('search', params.search);
    const query = qs.toString();
    return apiRequest(`/api/v1/requests${query ? `?${query}` : ''}`);
  },
  get: (id) => apiRequest(`/api/v1/requests/${id}`),
  create: (data) =>
    apiRequest('/api/v1/requests', {
      method: 'POST',
      body: data
    }),
  update: (id, data) =>
    apiRequest(`/api/v1/requests/${id}`, {
      method: 'PUT',
      body: data
    }),
  resubmit: (id) =>
    apiRequest(`/api/v1/requests/${id}/resubmit`, {
      method: 'POST'
    }),
  cancel: (id) =>
    apiRequest(`/api/v1/requests/${id}/cancel`, {
      method: 'POST'
    })
};
