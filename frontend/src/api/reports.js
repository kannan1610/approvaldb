import { apiRequest } from './client';

export const reportsApi = {
  approvalsSummary: () => apiRequest('/api/v1/reports/approvals'),
  auditLogs: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.page) qs.set('page', params.page);
    if (params.limit) qs.set('limit', params.limit);
    if (params.entityName) qs.set('entityName', params.entityName);
    if (params.action) qs.set('action', params.action);
    const query = qs.toString();
    return apiRequest(`/api/v1/reports/audit${query ? `?${query}` : ''}`);
  }
};
