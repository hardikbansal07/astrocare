'use client';

import React, { useState } from 'react';
import { useRouter } from 'next/navigation';
import { api } from '@/lib/api';
import { useAuthStore } from '@/store/authStore';
import { ShieldAlert, Lock, Mail, ArrowRight } from 'lucide-react';
import toast, { Toaster } from 'react-hot-toast';

export default function LoginPage() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const { setAuth } = useAuthStore();
  const router = useRouter();

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!email || !password) {
      toast.error('Please fill in all fields');
      return;
    }

    setLoading(true);
    try {
      const emailVal = email.trim();

      // Calls authentication endpoint
      const res = await api.post('/auth/login', {
        email: emailVal,
        password,
      });

      const token = res.data.token || res.data.access_token;
      const user = res.data.user;

      // Verify user is an admin or superadmin
      if (user?.role && user.role !== 'admin' && user.role !== 'superadmin' && user.role !== 'moderator') {
        toast.error('Access Denied: You must have an Admin role.');
        setLoading(false);
        return;
      }

      setAuth(token, {
        id: user?.id || '',
        username: user?.username || emailVal.split('@')[0],
        email: emailVal,
        role: user?.role || 'admin',
      });

      toast.success('Login successful! Redirecting...');
      setTimeout(() => {
        router.push('/');
      }, 500);
    } catch (err: any) {
      const msg = err.response?.data?.detail || 'Invalid credentials or connection error';
      toast.error(msg);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen bg-[#0A0A0F] flex items-center justify-center p-4">
      <Toaster position="top-right" />
      <div className="w-full max-w-md bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-8 shadow-2xl relative overflow-hidden">
        {/* Glow effect */}
        <div className="absolute -top-24 -right-24 w-48 h-48 bg-purple-600/20 rounded-full blur-3xl" />

        <div className="text-center mb-8 relative z-10">
          <div className="w-16 h-16 bg-gradient-to-tr from-purple-600 to-indigo-600 rounded-2xl flex items-center justify-center text-white mx-auto mb-4 shadow-xl shadow-purple-500/20">
            <ShieldAlert className="w-8 h-8" />
          </div>
          <h1 className="text-2xl font-bold text-slate-100">Admin Portal Login</h1>
          <p className="text-sm text-slate-400 mt-1">AstroCare Production Control Center</p>
        </div>

        <form onSubmit={handleLogin} className="space-y-5 relative z-10">
          <div>
            <label className="block text-xs font-semibold text-slate-300 uppercase tracking-wider mb-2">
              Username or Email
            </label>
            <div className="relative">
              <Mail className="w-5 h-5 text-slate-500 absolute left-3.5 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="admin@astrocare.app"
                className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm pl-11 pr-4 py-3 rounded-xl focus:outline-none focus:border-purple-500/50 transition-colors"
                required
              />
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-300 uppercase tracking-wider mb-2">
              Password
            </label>
            <div className="relative">
              <Lock className="w-5 h-5 text-slate-500 absolute left-3.5 top-1/2 -translate-y-1/2" />
              <input
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="••••••••••••"
                className="w-full bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm pl-11 pr-4 py-3 rounded-xl focus:outline-none focus:border-purple-500/50 transition-colors"
                required
              />
            </div>
          </div>

          <button
            type="submit"
            disabled={loading}
            className="w-full py-3.5 bg-gradient-to-r from-purple-600 to-indigo-600 hover:from-purple-500 hover:to-indigo-500 text-white font-semibold rounded-xl transition-all flex items-center justify-center gap-2 shadow-lg shadow-purple-600/25 disabled:opacity-50"
          >
            {loading ? 'Authenticating...' : 'Sign In to Dashboard'}
            {!loading && <ArrowRight className="w-4 h-4" />}
          </button>
        </form>

        <div className="mt-8 text-center text-xs text-slate-500 border-t border-[#1E1E3A] pt-4">
          Strictly Authorized Personnel Only • IP Logged
        </div>
      </div>
    </div>
  );
}
