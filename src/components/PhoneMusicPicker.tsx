import React, { useRef } from 'react';
import { ChevronLeft, FolderOpen, Music2, Upload } from 'lucide-react';
import { useLulama } from '../state/LulamaContext';
import { GlassCard, GlassCircleButton, LimePillButton } from './GlassUI';

export const PhoneMusicPickerButtons: React.FC<{
  compact?: boolean;
  onImported?: (count: number) => void;
}> = ({ compact = false, onImported }) => {
  const { importAudioFiles, pickMusicFolder, isImporting } = useLulama();
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const folderInputRef = useRef<HTMLInputElement | null>(null);

  const handleFiles = async (files: FileList | null) => {
    if (!files || files.length === 0) return;
    const count = await importAudioFiles(files);
    if (onImported) onImported(count);
  };

  const handleFolderClick = async () => {
    const res = await pickMusicFolder();
    if (res === 'unsupported') {
      folderInputRef.current?.click();
    } else if (res === 'ok' && onImported) {
      onImported(1);
    }
  };

  return (
    <>
      <input
        ref={fileInputRef}
        type="file"
        accept="audio/*,.mp3,.flac,.wav,.aac,.m4a,.ogg,.opus,.lrc"
        multiple
        className="hidden"
        onChange={(e) => {
          void handleFiles(e.target.files);
          e.target.value = '';
        }}
      />
      <input
        ref={folderInputRef}
        type="file"
        multiple
        // @ts-expect-error webkitdirectory is supported on Chromium/WebKit mobile/desktop browsers
        webkitdirectory=""
        directory=""
        className="hidden"
        onChange={(e) => {
          void handleFiles(e.target.files);
          e.target.value = '';
        }}
      />

      <div
        className={`flex ${compact ? 'flex-wrap gap-2' : 'flex-col sm:flex-row gap-2.5'} justify-center`}
      >
        <LimePillButton
          variant="cream"
          onClick={() => fileInputRef.current?.click()}
          className={compact ? 'h-10 px-4 text-xs' : 'h-12 px-5 text-sm'}
        >
          <Upload className="w-4 h-4" />
          {isImporting ? 'Scanning...' : 'Select songs from phone'}
        </LimePillButton>
        <LimePillButton
          variant="glass"
          onClick={handleFolderClick}
          className={compact ? 'h-10 px-4 text-xs' : 'h-12 px-5 text-sm'}
        >
          <FolderOpen className="w-4 h-4" />
          Select Music folder
        </LimePillButton>
      </div>
    </>
  );
};

export const EmptyLibraryStage: React.FC<{
  title?: string;
  subtitle?: string;
  showBack?: boolean;
}> = ({
  title = 'No music loaded yet',
  subtitle = 'Choose songs or a Music folder from your phone to play offline with full EQ and artwork.',
  showBack = true,
}) => {
  const { goBack, skin } = useLulama();

  return (
    <div className="flex-1 flex flex-col min-h-0 px-5 pt-4 pb-6">
      {showBack && (
        <header className="flex items-center">
          <GlassCircleButton size={42} aria-label="Back" onClick={goBack}>
            <ChevronLeft className="w-5 h-5" />
          </GlassCircleButton>
        </header>
      )}
      <div className="flex-1 flex items-center justify-center">
        <GlassCard className="w-full max-w-sm p-6 text-center space-y-4">
          <div
            className="w-14 h-14 mx-auto rounded-2xl flex items-center justify-center text-[#140B1C]"
            style={{
              background: `linear-gradient(135deg, ${skin.accent}, ${skin.glow})`,
            }}
          >
            <Music2 className="w-6 h-6 text-[#FFF9F6]" />
          </div>
          <div className="space-y-1.5">
            <h2 className="font-display text-xl font-semibold text-[#FFF9F6]">
              {title}
            </h2>
            <p className="text-xs leading-relaxed text-[#E5D9F2]/70">
              {subtitle}
            </p>
          </div>
          <PhoneMusicPickerButtons compact />
        </GlassCard>
      </div>
    </div>
  );
};
