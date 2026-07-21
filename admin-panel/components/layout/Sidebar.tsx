'use client';

import React from 'react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import {
  LayoutDashboard,
  Users,
  Heart,
  FileText,
  MessageSquare,
  Globe,
  Sparkles,
  Bell,
  Activity,
  LogOut,
  ShieldAlert,
} from 'lucide-react';
import { useAuthStore } from '@/store/authStore';

const navigation = [
  { name: 'Overview', href: '/', icon: LayoutDashboard },
  { name: 'Users', href: '/users', icon: Users },
  { name: 'Match Analytics', href: '/matches', icon: Heart },
  { name: 'Content Moderation', href: '/content', icon: FileText },
  { name: 'Chat Monitor', href: '/chat', icon: MessageSquare },
  { name: 'Communities', href: '/communities', icon: Globe },
  { name: 'Astrology Config', href: '/astrology', icon: Sparkles },
  { name: 'Notifications', href: '/notifications', icon: Bell },
  { name: 'System Monitor', href: '/system', icon: Activity },
];

export function Sidebar() {
  const pathname = usePathname();
  const { user, logout } = useAuthStore();

  return (
    <aside className="w-64 bg-[#0F0F1A] border-r border-[#1E1E3A] flex flex-col justify-between h-screen sticky top-0">
      <div>
        {/* Brand Header */}
        <div className="p-6 flex items-center gap-3 border-b border-[#1E1E3A]">
          <div className="w-10 h-10 rounded-xl bg-gradient-to-tr from-purple-600 to-indigo-500 flex items-center justify-center text-white font-bold shadow-lg shadow-purple-500/20">
            <ShieldAlert className="w-6 h-6" />
          </div>
          <div>
            <h1 className="font-bold text-lg text-slate-100 tracking-wide">AstroCare</h1>
            <span className="text-xs text-purple-400 font-medium px-2 py-0.5 rounded bg-purple-500/10 border border-purple-500/20">
              Admin Portal
            </span>
          </div>
        </div>

        {/* Navigation Items */}
        <nav className="p-4 space-y-1.5">
          {navigation.map((item) => {
            const isActive = pathname === item.href || (item.href !== '/' && pathname.startsWith(item.href));
            const Icon = item.icon;
            return (
              <Link
                key={item.name}
                href={item.href}
                className={`flex items-center gap-3 px-4 py-3 rounded-xl text-sm font-medium transition-all ${
                  isActive
                    ? 'bg-purple-600/20 text-purple-400 border border-purple-500/30 shadow-sm'
                    : 'text-slate-400 hover:text-slate-200 hover:bg-[#14142A]'
                }`}
              >
                <Icon className={`w-5 h-5 ${isActive ? 'text-purple-400' : 'text-slate-400'}`} />
                {item.name}
              </Link>
            );
          })}
        </nav>
      </div>

      {/* Admin User Footer */}
      <div className="p-4 border-t border-[#1E1E3A] bg-[#0A0A0F]">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-9 h-9 rounded-full bg-purple-500/20 border border-purple-500/40 flex items-center justify-center text-purple-300 font-semibold text-sm">
              {user?.username?.[0]?.toUpperCase() || 'A'}
            </div>
            <div className="truncate max-w-[110px]">
              <p className="text-sm font-medium text-slate-200 truncate">{user?.username || 'Admin'}</p>
              <p className="text-xs text-purple-400 capitalize">{user?.role || 'Superadmin'}</p>
            </div>
          </div>
          <button
            onClick={() => {
              logout();
              window.location.href = '/login';
            }}
            title="Logout"
            className="p-2 text-slate-400 hover:text-red-400 hover:bg-red-500/10 rounded-lg transition-colors"
          >
            <LogOut className="w-5 h-5" />
          </button>
        </div>
      </div>
    </aside>
  );
}
