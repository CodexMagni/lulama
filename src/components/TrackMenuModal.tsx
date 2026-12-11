import React, { useState } from 'react';
import {
  Disc3,
  Heart,
  ListEnd,
  ListPlus,
  Play,
  Share2,
  Tag,
  Trash2,
  User,
  X,
} from 'lucide-react';
import { useLulama } from '../state/LulamaContext';
import type { Track } from '../types/lulama';
import { GlassCircleButton, LimePillButton } from './GlassUI';

export const TrackMenuModal: React.FC<{
  track: Track | null;
  onClose: () => void;
}> = ({ track, onClose }) => {
  const {
    playNextInQueue,
    addToQueue,
    toggleLikeTrack,
    playlists,
    addTrackToPlaylist,
    updateTrackTags,
    removeTrack,
    navigate,
    showToast,
    skin,
  } = useLulama();

  const [mode, setMode] = useState<'menu' | 'playlist' | 'tags'>('menu');
  const [title, setTitle] = useState(track?.title ?? '');
  const [artist, setArtist] = useState(track?.artist ?? '');
  const [album, setAlbum] = useState(track?.album ?? '');
  const [genre, setGenre] = useState(track?.genre ?? '');

  if (!track) return null;

  const handleShare = async () => {
    const shareText = `${track.title} — ${track.artist} (${track.album})`;
    if (navigator.share) {
      try {
        await navigator.share({ title: track.title, text: shareText });
      } catch {
        // User cancelled share
      }
    } else if (navigator.clipboard) {
      await navigator.clipboard.writeText(shareText);
      showToast('Song info copied to share');
    }
    onClose();
  };

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label={`Actions for ${track.title}`}
      className="fixed inset-0 z-50 flex items-end sm:items-center justify-center bg-[#0C0612]/75 backdrop-blur-md p-3"
      onClick={onClose}
    >
      <div
        className="w-full max-w-md rounded-[32px] p-5 shadow-2xl"
        style={{
          backgroundColor: 'rgba(26, 14, 38, 0.94)',
          border: '1px solid rgba(255, 229, 214, 0.22)',
          backdropFilter: 'blur(28px)',
        }}
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex items-center justify-between gap-3 pb-4 border-b border-white/10">
          <div className="flex items-center gap-3 min-w-0">
            <img
              src={track.artworkUrl}
              alt={track.title}
              className="w-12 h-12 rounded-2xl object-cover shrink-0 border border-white/15"
            />
            <div className="min-w-0">
              <div className="text-base font-semibold text-[#FFF9F6] truncate">
                {track.title}
              </div>
              <div className="text-xs text-[#E5D9F2]/65 truncate">
                {track.artist} · {track.album} · {track.format}
                {track.bitDepth ? ` ${track.bitDepth}` : ''}
              </div>
            </div>
          </div>
          <GlassCircleButton size={38} aria-label="Close track menu" onClick={onClose}>
            <X className="w-4 h-4" />
          </GlassCircleButton>
        </div>

        {mode === 'menu' && (
          <div className="pt-3 grid grid-cols-1 gap-1">
            <button
              type="button"
              onClick={() => {
                playNextInQueue(track.id);
                onClose();
              }}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-[#FFF9F6] hover:bg-white/10 cursor-pointer text-left"
            >
              <Play className="w-4 h-4" style={{ color: skin.accent }} /> Play next
            </button>
            <button
              type="button"
              onClick={() => {
                addToQueue(track.id);
                onClose();
              }}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-[#FFF9F6] hover:bg-white/10 cursor-pointer text-left"
            >
              <ListEnd className="w-4 h-4 text-[#E5D9F2]/75" /> Add to queue
            </button>
            <button
              type="button"
              onClick={() => setMode('playlist')}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-[#FFF9F6] hover:bg-white/10 cursor-pointer text-left"
            >
              <ListPlus className="w-4 h-4 text-[#E5D9F2]/75" /> Add to playlist
            </button>
            <button
              type="button"
              onClick={() => {
                toggleLikeTrack(track.id);
                onClose();
              }}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-[#FFF9F6] hover:bg-white/10 cursor-pointer text-left"
            >
              <Heart className="w-4 h-4 text-[#E5D9F2]/75" />
              {track.liked ? 'Remove from Liked' : 'Like song'}
            </button>
            <button
              type="button"
              onClick={() => {
                setTitle(track.title);
                setArtist(track.artist);
                setAlbum(track.album);
                setGenre(track.genre);
                setMode('tags');
              }}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-[#FFF9F6] hover:bg-white/10 cursor-pointer text-left"
            >
              <Tag className="w-4 h-4 text-[#E5D9F2]/75" /> Edit tags & cover
            </button>
            <button
              type="button"
              onClick={() => {
                navigate('album', { album: track.album });
                onClose();
              }}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-[#FFF9F6] hover:bg-white/10 cursor-pointer text-left"
            >
              <Disc3 className="w-4 h-4 text-[#E5D9F2]/75" /> Go to album
            </button>
            <button
              type="button"
              onClick={() => {
                navigate('artist', { artist: track.artist });
                onClose();
              }}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-[#FFF9F6] hover:bg-white/10 cursor-pointer text-left"
            >
              <User className="w-4 h-4 text-[#E5D9F2]/75" /> Go to artist
            </button>
            <button
              type="button"
              onClick={handleShare}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-[#FFF9F6] hover:bg-white/10 cursor-pointer text-left"
            >
              <Share2 className="w-4 h-4 text-[#E5D9F2]/75" /> Share
            </button>
            <button
              type="button"
              onClick={() => {
                void removeTrack(track.id);
                onClose();
              }}
              className="h-11 px-3 rounded-2xl flex items-center gap-3 text-sm text-rose-300 hover:bg-white/10 cursor-pointer text-left"
            >
              <Trash2 className="w-4 h-4" /> Remove from library
            </button>
          </div>
        )}

        {mode === 'playlist' && (
          <div className="pt-4 space-y-2">
            <div className="text-xs uppercase tracking-[0.14em] text-[#E5D9F2]/60 mb-2">
              Choose playlist
            </div>
            {playlists.map((pl) => (
              <button
                key={pl.id}
                type="button"
                onClick={() => {
                  addTrackToPlaylist(pl.id, track.id);
                  onClose();
                }}
                className="w-full h-11 px-3.5 rounded-2xl bg-white/6 hover:bg-white/12 flex items-center justify-between text-sm text-[#FFF9F6] cursor-pointer"
              >
                <span>{pl.name}</span>
                <span className="text-xs text-[#E5D9F2]/55">{pl.trackIds.length} songs</span>
              </button>
            ))}
            <div className="pt-2 flex justify-end">
              <LimePillButton variant="glass" onClick={() => setMode('menu')}>
                Back
              </LimePillButton>
            </div>
          </div>
        )}

        {mode === 'tags' && (
          <div className="pt-4 space-y-3">
            <label className="block">
              <span className="text-[11px] uppercase tracking-[0.14em] text-[#E5D9F2]/60">
                Title
              </span>
              <input
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                className="mt-1 w-full h-10 px-3.5 rounded-2xl bg-white/8 border border-[#FFE5D6]/20 text-sm text-[#FFF9F6] focus:outline-none focus:border-[#FFBE98]"
              />
            </label>
            <label className="block">
              <span className="text-[11px] uppercase tracking-[0.14em] text-[#E5D9F2]/60">
                Artist
              </span>
              <input
                value={artist}
                onChange={(e) => setArtist(e.target.value)}
                className="mt-1 w-full h-10 px-3.5 rounded-2xl bg-white/8 border border-[#FFE5D6]/20 text-sm text-[#FFF9F6] focus:outline-none focus:border-[#FFBE98]"
              />
            </label>
            <div className="grid grid-cols-2 gap-2">
              <label className="block">
                <span className="text-[11px] uppercase tracking-[0.14em] text-[#E5D9F2]/60">
                  Album
                </span>
                <input
                  value={album}
                  onChange={(e) => setAlbum(e.target.value)}
                  className="mt-1 w-full h-10 px-3.5 rounded-2xl bg-white/8 border border-[#FFE5D6]/20 text-sm text-[#FFF9F6] focus:outline-none focus:border-[#FFBE98]"
                />
              </label>
              <label className="block">
                <span className="text-[11px] uppercase tracking-[0.14em] text-[#E5D9F2]/60">
                  Genre
                </span>
                <input
                  value={genre}
                  onChange={(e) => setGenre(e.target.value)}
                  className="mt-1 w-full h-10 px-3.5 rounded-2xl bg-white/8 border border-[#FFE5D6]/20 text-sm text-[#FFF9F6] focus:outline-none focus:border-[#FFBE98]"
                />
              </label>
            </div>
            <label className="block">
              <span className="text-[11px] uppercase tracking-[0.14em] text-[#E5D9F2]/60">
                Cover artwork (optional)
              </span>
              <input
                type="file"
                accept="image/*"
                onChange={(e) => {
                  const file = e.target.files?.[0];
                  if (file) {
                    const url = URL.createObjectURL(file);
                    updateTrackTags(track.id, { artworkUrl: url }, file);
                  }
                }}
                className="mt-1 block w-full text-xs text-[#E5D9F2]/75"
              />
            </label>
            <div className="pt-2 flex gap-2 justify-end">
              <LimePillButton variant="glass" onClick={() => setMode('menu')}>
                Cancel
              </LimePillButton>
              <LimePillButton
                variant="cream"
                onClick={() => {
                  updateTrackTags(track.id, {
                    title: title.trim() || track.title,
                    artist: artist.trim() || track.artist,
                    album: album.trim() || track.album,
                    genre: genre.trim() || track.genre,
                  });
                  onClose();
                }}
              >
                Save tags
              </LimePillButton>
            </div>
          </div>
        )}
      </div>
    </div>
  );
};
