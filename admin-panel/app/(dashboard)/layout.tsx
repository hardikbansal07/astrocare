'use client';

import React, { useEffect, useState } from 'react';
import { useRouter, usePathname } from 'next/navigation';
import { Sidebar } from '@/components/layout/Sidebar';
import { Topbar } from '@/components/layout/Topbar';
import { useAuthStore } from '@/store/authStore';
import { Toaster } from 'react-hot-toast';

export default function DashboardLayout({ children }: { children: React.ReactNode }) {
  const { token, initAuth } = useAuthStore();
  const router = useRouter();
  const pathname = usePathname();
  const [mounted, setMounted] = useState(false);

  useEffect(() => {
    initAuth();
    setMounted(true);
  }, [initAuth]);

  useEffect(() => {
    if (mounted && !token) {
      router.push('/login');
    }
  }, [mounted, token, router]);

  if (!mounted || !token) {
    return (
      <div className="min-h-screen bg-[#0A0A0F] flex items-center justify-center text-slate-400">
        <div className="flex flex-col items-center gap-3">
          <div className="w-8 h-8 border-2 border-purple-500 border-t-transparent rounded-full animate-spin" />
          <p className="text-sm">Verifying Admin Session...</p>
        </div>
      </div>
    );
  }

  // Get dynamic title based on path
  const getTitle = () => {
    if (pathname === '/') return 'Overview Dashboard';
    if (pathname.startsWith('/users')) return 'User Management';
    if (pathname.startsWith('/matches')) return 'Match Analytics & Compatibility';
    if (pathname.startsWith('/content')) return 'Content Moderation';
    if (pathname.startsWith('/chat')) return 'Chat & Communication Monitor';
    if (pathname.startsWith('/communities')) return 'Community Management';
    if (pathname.startsWith('/astrology')) return 'Astrology Config & Feature Flags';
    if (pathname.startsWith('/notifications')) return 'Push Notification Broadcaster';
    if (pathname.startsWith('/system')) return 'System Health & Monitor';
    return 'Admin Panel';
  };

  return (
    <div className="flex min-h-screen bg-[#0A0A0F] text-slate-100">
      <Toaster position="top-right" />
      <Sidebar />
      <div className="flex-1 flex flex-col min-w-0">
        <Topbar title={getTitle()} />
        <main className="p-8 flex-1">{children}</main>
      </div>
    </div>
  );
}
