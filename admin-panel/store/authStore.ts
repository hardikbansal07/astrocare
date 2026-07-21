import { create } from 'zustand';

interface AdminUserObj {
  id: string;
  username: string;
  email?: string;
  role: string;
}

interface AuthState {
  token: string | null;
  user: AdminUserObj | null;
  setAuth: (token: string, user: AdminUserObj) => void;
  logout: () => void;
  initAuth: () => void;
}

export const useAuthStore = create<AuthState>((set) => ({
  token: null,
  user: null,
  setAuth: (token, user) => {
    if (typeof window !== 'undefined') {
      localStorage.setItem('astrocare_admin_token', token);
      localStorage.setItem('astrocare_admin_user', JSON.stringify(user));
    }
    set({ token, user });
  },
  logout: () => {
    if (typeof window !== 'undefined') {
      localStorage.removeItem('astrocare_admin_token');
      localStorage.removeItem('astrocare_admin_user');
    }
    set({ token: null, user: null });
  },
  initAuth: () => {
    if (typeof window !== 'undefined') {
      const token = localStorage.getItem('astrocare_admin_token');
      const userStr = localStorage.getItem('astrocare_admin_user');
      if (token && userStr) {
        try {
          const user = JSON.parse(userStr);
          set({ token, user });
        } catch {
          localStorage.removeItem('astrocare_admin_token');
          localStorage.removeItem('astrocare_admin_user');
        }
      }
    }
  },
}));
