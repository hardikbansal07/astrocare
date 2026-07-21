import axios from 'axios';

const API_BASE = process.env.NEXT_PUBLIC_API_URL || 'https://astrocare-backend-aza4a6hab4hpgtfx.centralindia-01.azurewebsites.net/api/v1';

export const api = axios.create({
  baseURL: API_BASE,
  headers: {
    'Content-Type': 'application/json',
  },
});

// Attach token interceptor
api.interceptors.request.use((config) => {
  if (typeof window !== 'undefined') {
    const token = localStorage.getItem('astrocare_admin_token');
    if (token) {
      config.headers.Authorization = `Bearer ${token}`;
    }
  }
  return config;
});

// Handle token expiration
api.interceptors.response.use(
  (response) => response,
  (error) => {
    if (error.response?.status === 401 && typeof window !== 'undefined') {
      if (!window.location.pathname.includes('/login')) {
        localStorage.removeItem('astrocare_admin_token');
        localStorage.removeItem('astrocare_admin_user');
        window.location.href = '/login';
      }
    }
    return Promise.reject(error);
  }
);
