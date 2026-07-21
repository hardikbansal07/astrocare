'use client';

import React, { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { AstroConfig } from '@/lib/types';
import { Sparkles, Sliders, ToggleLeft, ToggleRight, Save } from 'lucide-react';
import toast from 'react-hot-toast';

export default function AstrologyConfigPage() {
  const [config, setConfig] = useState<AstroConfig | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  const fetchConfig = async () => {
    setLoading(true);
    try {
      const res = await api.get('/admin/astrology/config');
      setConfig(res.data);
    } catch (err) {
      console.error('Failed to fetch astrology config', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchConfig();
  }, []);

  const handleWeightChange = (key: keyof AstroConfig['guna_weights'], val: number) => {
    if (!config) return;
    setConfig({
      ...config,
      guna_weights: {
        ...config.guna_weights,
        [key]: val,
      },
    });
  };

  const handleThresholdChange = (key: keyof AstroConfig['match_thresholds'], val: number) => {
    if (!config) return;
    setConfig({
      ...config,
      match_thresholds: {
        ...config.match_thresholds,
        [key]: val,
      },
    });
  };

  const handleFlagToggle = (key: keyof AstroConfig['feature_flags']) => {
    if (!config) return;
    setConfig({
      ...config,
      feature_flags: {
        ...config.feature_flags,
        [key]: !config.feature_flags[key],
      },
    });
  };

  const handleSaveConfig = async () => {
    if (!config) return;
    setSaving(true);
    try {
      await api.put('/admin/astrology/config', {
        guna_weights: config.guna_weights,
        match_thresholds: config.match_thresholds,
      });
      await api.put('/admin/astrology/feature-flags', config.feature_flags);
      toast.success('Astrology Config & Feature Flags updated!');
    } catch (err) {
      toast.error('Failed to save configuration');
    } finally {
      setSaving(false);
    }
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <div className="w-8 h-8 border-2 border-purple-500 border-t-transparent rounded-full animate-spin" />
      </div>
    );
  }

  return (
    <div className="space-y-8 max-w-5xl mx-auto">
      {/* Header Save Button Bar */}
      <div className="flex items-center justify-between bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-4 shadow-lg">
        <div>
          <h3 className="font-bold text-slate-100 text-base">Astrology Engine Controls</h3>
          <p className="text-xs text-slate-400">Tune Guna Milan scoring & remote feature flags live</p>
        </div>
        <button
          onClick={handleSaveConfig}
          disabled={saving}
          className="px-5 py-2.5 bg-gradient-to-r from-purple-600 to-indigo-600 hover:from-purple-500 hover:to-indigo-500 text-white font-semibold text-xs rounded-xl shadow-lg shadow-purple-600/25 flex items-center gap-2 transition-all disabled:opacity-50"
        >
          <Save className="w-4 h-4" /> {saving ? 'Saving...' : 'Save Configuration'}
        </button>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        {/* Guna Milan Weights Editor */}
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl space-y-5">
          <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 border-b border-[#1E1E3A] pb-3">
            <Sliders className="w-5 h-5 text-purple-400" /> Guna Milan Scoring Weights (36 Max)
          </h3>

          <div className="space-y-4">
            {config &&
              Object.entries(config.guna_weights).map(([guna, val]) => (
                <div key={guna} className="space-y-1.5">
                  <div className="flex justify-between text-xs font-semibold text-slate-300 capitalize">
                    <span>{guna.replace('_', ' ')}</span>
                    <span className="text-purple-400">{val} Points</span>
                  </div>
                  <input
                    type="range"
                    min="0"
                    max="10"
                    value={val}
                    onChange={(e) =>
                      handleWeightChange(guna as keyof AstroConfig['guna_weights'], parseInt(e.target.value))
                    }
                    className="w-full accent-purple-500 bg-[#0A0A0F] h-2 rounded-lg cursor-pointer"
                  />
                </div>
              ))}
          </div>
        </div>

        {/* Match Thresholds & Remote Feature Flags */}
        <div className="space-y-6">
          {/* Minimum Match Thresholds */}
          <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl space-y-4">
            <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 border-b border-[#1E1E3A] pb-3">
              <Sparkles className="w-5 h-5 text-amber-400" /> Minimum Match Thresholds (Out of 36)
            </h3>

            {config && (
              <div className="space-y-3">
                <div className="flex items-center justify-between text-xs">
                  <span className="text-slate-300 font-semibold">Life Partner Minimum Score</span>
                  <input
                    type="number"
                    value={config.match_thresholds.life_partner}
                    onChange={(e) => handleThresholdChange('life_partner', parseInt(e.target.value) || 0)}
                    className="w-20 bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-xs px-2 py-1 rounded-lg text-right"
                  />
                </div>

                <div className="flex items-center justify-between text-xs">
                  <span className="text-slate-300 font-semibold">Business Partner Minimum Score</span>
                  <input
                    type="number"
                    value={config.match_thresholds.business_partner}
                    onChange={(e) => handleThresholdChange('business_partner', parseInt(e.target.value) || 0)}
                    className="w-20 bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-xs px-2 py-1 rounded-lg text-right"
                  />
                </div>

                <div className="flex items-center justify-between text-xs">
                  <span className="text-slate-300 font-semibold">Friend Minimum Score</span>
                  <input
                    type="number"
                    value={config.match_thresholds.friend}
                    onChange={(e) => handleThresholdChange('friend', parseInt(e.target.value) || 0)}
                    className="w-20 bg-[#0A0A0F] border border-[#1E1E3A] text-slate-200 text-xs px-2 py-1 rounded-lg text-right"
                  />
                </div>
              </div>
            )}
          </div>

          {/* Remote Feature Flags */}
          <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl space-y-4">
            <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 border-b border-[#1E1E3A] pb-3">
              <ToggleRight className="w-5 h-5 text-emerald-400" /> Remote App Feature Flags
            </h3>

            {config && (
              <div className="space-y-3">
                {Object.entries(config.feature_flags).map(([flag, enabled]) => (
                  <div key={flag} className="flex items-center justify-between p-3 rounded-xl bg-[#0A0A0F] border border-[#1E1E3A]">
                    <span className="text-xs font-semibold text-slate-300 capitalize">{flag.replace(/_/g, ' ')}</span>
                    <button
                      onClick={() => handleFlagToggle(flag as keyof AstroConfig['feature_flags'])}
                      className={`px-3 py-1 rounded-full text-xs font-semibold flex items-center gap-1 transition-all ${
                        enabled
                          ? 'bg-emerald-500/10 text-emerald-400 border border-emerald-500/20'
                          : 'bg-red-500/10 text-red-400 border border-red-500/20'
                      }`}
                    >
                      {enabled ? 'Active' : 'Disabled'}
                    </button>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
