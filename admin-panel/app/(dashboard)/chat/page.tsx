'use client';

import React, { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { AdminConversation, AdminMessage } from '@/lib/types';
import { MessageSquare, Trash2, ArrowLeft } from 'lucide-react';
import toast from 'react-hot-toast';

export default function ChatMonitorPage() {
  const [conversations, setConversations] = useState<AdminConversation[]>([]);
  const [selectedConv, setSelectedConv] = useState<AdminConversation | null>(null);
  const [messages, setMessages] = useState<AdminMessage[]>([]);
  const [loadingConvs, setLoadingConvs] = useState(true);
  const [loadingMsgs, setLoadingMsgs] = useState(false);

  const fetchConversations = async () => {
    setLoadingConvs(true);
    try {
      const res = await api.get('/admin/conversations');
      setConversations(res.data.conversations);
    } catch (err) {
      console.error('Failed to fetch conversations', err);
    } finally {
      setLoadingConvs(false);
    }
  };

  useEffect(() => {
    fetchConversations();
  }, []);

  const handleSelectConv = async (conv: AdminConversation) => {
    setSelectedConv(conv);
    setLoadingMsgs(true);
    try {
      const res = await api.get(`/admin/conversations/${conv.id}/messages`);
      setMessages(res.data.messages);
    } catch (err) {
      toast.error('Failed to load conversation messages');
    } finally {
      setLoadingMsgs(false);
    }
  };

  const handleDeleteMessage = async (msgId: string) => {
    if (!confirm('Are you sure you want to delete this message?')) return;
    try {
      await api.delete(`/admin/messages/${msgId}`);
      toast.success('Message deleted');
      setMessages((prev) => prev.filter((m) => m.id !== msgId));
    } catch (err) {
      toast.error('Failed to delete message');
    }
  };

  return (
    <div className="space-y-6">
      {!selectedConv ? (
        /* CONVERSATIONS LIST */
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl">
          <h3 className="text-base font-bold text-slate-100 flex items-center gap-2 mb-6">
            <MessageSquare className="w-5 h-5 text-purple-400" /> Active Private Conversations
          </h3>

          {loadingConvs ? (
            <div className="text-center py-12 text-slate-500">Loading chat rooms...</div>
          ) : conversations.length === 0 ? (
            <div className="text-center py-12 text-slate-500">No active conversations found.</div>
          ) : (
            <div className="divide-y divide-[#1E1E3A]">
              {conversations.map((conv) => (
                <div
                  key={conv.id}
                  onClick={() => handleSelectConv(conv)}
                  className="py-4 px-3 flex items-center justify-between hover:bg-[#14142A] rounded-xl cursor-pointer transition-colors"
                >
                  <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-full bg-purple-500/20 border border-purple-500/30 flex items-center justify-center font-bold text-purple-300 text-sm">
                      {conv.user1.name[0]?.toUpperCase()}
                    </div>
                    <div>
                      <div className="font-semibold text-slate-200 text-sm">
                        {conv.user1.name} & <span className="text-purple-400">{conv.user2.name}</span>
                      </div>
                      <div className="text-xs text-slate-500 mt-0.5">
                        {conv.message_count} messages • Last active: {new Date(conv.updated_at).toLocaleDateString()}
                      </div>
                    </div>
                  </div>

                  <button className="px-3 py-1.5 bg-purple-600/20 text-purple-400 border border-purple-500/30 text-xs font-semibold rounded-lg hover:bg-purple-600/30">
                    Inspect Chat
                  </button>
                </div>
              ))}
            </div>
          )}
        </div>
      ) : (
        /* MESSAGE TIMELINE VIEW */
        <div className="bg-[#0F0F1A] border border-[#1E1E3A] rounded-2xl p-6 shadow-xl space-y-6">
          <div className="flex items-center justify-between border-b border-[#1E1E3A] pb-4">
            <button
              onClick={() => setSelectedConv(null)}
              className="flex items-center gap-2 text-slate-400 hover:text-slate-200 text-xs font-semibold"
            >
              <ArrowLeft className="w-4 h-4" /> Back to Rooms List
            </button>
            <div className="text-sm font-bold text-slate-200">
              {selectedConv.user1.name} ↔ {selectedConv.user2.name}
            </div>
          </div>

          <div className="space-y-3 max-h-[500px] overflow-y-auto pr-2">
            {loadingMsgs ? (
              <div className="text-center py-12 text-slate-500">Loading messages...</div>
            ) : messages.length === 0 ? (
              <div className="text-center py-12 text-slate-500">No messages in this chat.</div>
            ) : (
              messages.map((msg) => {
                const isUser1 = msg.sender_id === selectedConv.user1.id;
                const senderName = isUser1 ? selectedConv.user1.name : selectedConv.user2.name;

                return (
                  <div
                    key={msg.id}
                    className={`flex flex-col ${isUser1 ? 'items-start' : 'items-end'}`}
                  >
                    <div className="text-[10px] text-slate-500 mb-1 px-1">{senderName}</div>
                    <div
                      className={`group relative max-w-md p-3 rounded-2xl text-sm border ${
                        isUser1
                          ? 'bg-[#14142A] border-[#1E1E3A] text-slate-200'
                          : 'bg-purple-600/20 border-purple-500/30 text-purple-200'
                      }`}
                    >
                      <p>{msg.content}</p>
                      <div className="text-[10px] text-slate-400 mt-1 text-right">
                        {new Date(msg.created_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                      </div>

                      {/* Hover delete button */}
                      <button
                        onClick={() => handleDeleteMessage(msg.id)}
                        className="opacity-0 group-hover:opacity-100 transition-opacity absolute -top-2 -right-2 p-1 bg-red-600 text-white rounded-full shadow-lg"
                        title="Delete Message"
                      >
                        <Trash2 className="w-3 h-3" />
                      </button>
                    </div>
                  </div>
                );
              })
            )}
          </div>
        </div>
      )}
    </div>
  );
}
