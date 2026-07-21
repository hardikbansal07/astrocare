'use client';

import React from 'react';
import { Search, Bell, ShieldCheck, RefreshCw } from 'lucide-react';

interface TopbarProps {
  title?: string;
  onRefresh?: () => void;
}

export function Topbar({ title = 'Dashboard Overview', onRefresh }: TopbarProps) {
  return (
    <header className="h-16 bg-[#0F0F1A]/80 backdrop-blur-md border-b border-[#1E1E3A] px-8 flex items-center justify-between sticky top-0 z-40">
      <div className="flex items-center gap-4">
        <h2 className="text-xl font-bold text-slate-100">{title}</h2>
        {onRefresh && (
          <button
            onClick={onRefresh}
            className="p-2 text-slate-400 hover:text-purple-400 hover:bg-[#14142A] rounded-lg transition-colors"
            title="Refresh Data"
          >
            <RefreshCw className="w-4 h-4" />
          </button>
        )}
      </div>

      <div className="flex items-center gap-6">
        {/* Search Bar */}
        <div className="relative">
          <Search className="w-4 h-4 text-slate-500 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search system..."
            className="bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-sm pl-9 pr-4 py-1.5 rounded-xl focus:outline-none focus:border-purple-500/50 w-64 placeholder:text-slate-500"
          />
        </div>

        {/* System Status Pill */}
        <div className="flex items-center gap-2 px-3 py-1.5 rounded-full bg-emerald-500/10 border border-emerald-500/20 text-emerald-400 text-xs font-medium">
          <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse" />
          System Operational
        </div>

        {/* Security Badge */}
        <div className="flex items-center gap-1.5 text-xs text-slate-400 border-l border-[#1E1E3A] pl-4">
          <ShieldCheck className="w-4 h-4 text-purple-400" />
          <span>SSL Secured</span>
        </div>
      </div>
    </header>
  );
}
