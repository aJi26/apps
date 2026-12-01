<script setup>
import { ref, computed, watch } from 'vue';
import { router } from '@inertiajs/vue3';

const props = defineProps({
  isOpen: Boolean,
  photo: Object,
  photos: {
    type: Array,
    default: () => [],
  },
  currentIndex: {
    type: Number,
    default: 0,
  },
});

const emit = defineEmits(['close', 'prev', 'next', 'delete']);

const commentText = ref('');
const sendingComment = ref(false);
const feedbackMessage = ref('');
const feedbackError = ref('');

const hasMultiple = computed(() => props.photos.length > 1);
const displayIndex = computed(() => {
  if (props.photos.length === 0) return '1 / 1';
  return `${props.currentIndex + 1} / ${props.photos.length}`;
});

const currentPhoto = computed(() => {
  if (props.photos.length > 0 && props.photos[props.currentIndex]) {
    return props.photos[props.currentIndex];
  }
  return props.photo;
});

watch(
  () => [props.currentIndex, props.isOpen],
  () => {
    commentText.value = '';
    feedbackMessage.value = '';
    feedbackError.value = '';
  }
);

const sendComment = () => {
  const trimmed = commentText.value.trim();
  if (!trimmed || !currentPhoto.value || sendingComment.value) return;

  sendingComment.value = true;
  feedbackMessage.value = '';
  feedbackError.value = '';

  router.post(
    `/admin/portraits/${currentPhoto.value.id}/comment`,
    { comment: trimmed },
    {
      preserveScroll: true,
      onSuccess: () => {
        commentText.value = '';
        feedbackMessage.value = 'Terkirim ke notifikasi HP user ✓';
      },
      onError: (errors) => {
        feedbackError.value = errors.comment || 'Gagal mengirim notifikasi.';
      },
      onFinish: () => {
        sendingComment.value = false;
      },
    }
  );
};
</script>

<template>
  <div
    v-if="isOpen && currentPhoto"
    class="fixed inset-0 z-50 flex items-center justify-center bg-black/60 p-4 backdrop-blur-sm transition-all"
    @click.self="emit('close')"
  >
    <div class="relative w-full max-w-sm overflow-hidden rounded-[2.5rem] bg-[#FAF7F2] p-5 shadow-2xl border border-[#EAE7E1] animate-in fade-in zoom-in-95 duration-200 max-h-[92vh] overflow-y-auto">
      
      <!-- Header Navigation -->
      <div class="mb-4 flex items-center justify-between text-[#2C3E35]">
        <button
          @click="emit('close')"
          type="button"
          class="flex h-8 w-8 items-center justify-center rounded-full hover:bg-[#E8ECE9] transition"
        >
          <svg class="h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24" stroke-width="2.5">
            <path stroke-linecap="round" stroke-linejoin="round" d="M15 19l-7-7 7-7" />
          </svg>
        </button>

        <div class="flex items-center gap-2 px-3 py-1 bg-white border border-[#EAE7E1] rounded-full shadow-xs">
          <button 
            v-if="hasMultiple"
            @click.stop="emit('prev')"
            type="button" 
            class="text-[#8A9992] hover:text-[#2C3E35] p-0.5 transition"
            title="Previous"
          >
            <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M15 19l-7-7 7-7"/></svg>
          </button>

          <span class="text-xs font-semibold tracking-wider text-[#2C3E35]">
            {{ displayIndex }}
          </span>

          <button 
            v-if="hasMultiple"
            @click.stop="emit('next')"
            type="button" 
            class="text-[#8A9992] hover:text-[#2C3E35] p-0.5 transition"
            title="Next"
          >
            <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M9 5l7 7-7 7"/></svg>
          </button>
        </div>

        <button
          @click="emit('close')"
          type="button"
          class="flex h-8 w-8 items-center justify-center rounded-full hover:bg-[#E8ECE9] text-[#8A9992] hover:text-[#2C3E35] transition"
        >
          <svg class="h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24" stroke-width="2">
            <path stroke-linecap="round" stroke-linejoin="round" d="M6 18L18 6M6 6l12 12" />
          </svg>
        </button>
      </div>

      <!-- Main Photo Frame -->
      <div class="relative aspect-[3/4] w-full overflow-hidden rounded-[2rem] bg-gray-100 shadow-md border border-[#EAE7E1]">
        <img 
          :src="currentPhoto.image_url || currentPhoto.url" 
          :alt="currentPhoto.date" 
          class="h-full w-full object-cover transition-transform duration-300 hover:scale-105" 
        />
        
        <div class="absolute inset-x-0 bottom-0 h-16 bg-gradient-to-t from-black/50 to-transparent pointer-events-none"></div>
        <div class="absolute bottom-3 left-4 text-white text-xs font-medium drop-shadow-md">
          {{ currentPhoto.date }}
        </div>
      </div>

      <!-- Info & Actions -->
      <div class="mt-4 px-1">
        <div class="mb-3 flex items-center justify-between">
          <div class="flex items-center gap-3">
            <img 
              v-if="currentPhoto.avatar" 
              :src="currentPhoto.avatar" 
              alt="Avatar" 
              class="w-10 h-10 rounded-full object-cover border border-[#EAE7E1]"
            />
            <div v-else class="w-10 h-10 rounded-full bg-[#E8ECE9] text-[#2C3E35] font-bold flex items-center justify-center text-xs">
              {{ (currentPhoto.user_name || 'U').substring(0, 2).toUpperCase() }}
            </div>
            <div>
              <h4 class="text-sm font-bold text-[#2C3E35] font-serif">{{ currentPhoto.user_name || 'User Potret' }}</h4>
              <p class="text-[11px] text-[#8A9992]">{{ currentPhoto.uploaded_at || currentPhoto.time || currentPhoto.date }}</p>
            </div>
          </div>
        </div>

        <p
          v-if="currentPhoto.caption"
          class="mb-3 text-xs text-[#2C3E35] bg-white border border-[#EAE7E1] rounded-2xl px-3.5 py-2.5 leading-relaxed"
        >
          “{{ currentPhoto.caption }}”
        </p>

        <!-- Form Komentar Admin -->
        <form @submit.prevent="sendComment" class="mb-3 space-y-1">
          <div class="flex items-center gap-1.5">
            <input
              v-model="commentText"
              type="text"
              maxlength="200"
              placeholder="Balas ke notif HP user..."
              class="flex-1 px-3 py-2 bg-white border border-[#EAE7E1] rounded-2xl text-xs text-[#2C3E35] placeholder-[#8A9992] focus:outline-none focus:ring-2 focus:ring-[#2C3E35]"
            />
            <button
              type="submit"
              :disabled="!commentText.trim() || sendingComment"
              class="px-3.5 py-2 rounded-2xl bg-[#2C3E35] text-white text-xs font-bold transition hover:bg-[#202e27] disabled:opacity-40"
            >
              {{ sendingComment ? '...' : 'Kirim' }}
            </button>
          </div>
          <p v-if="feedbackMessage" class="text-[11px] font-medium text-emerald-700 px-1">
            {{ feedbackMessage }}
          </p>
          <p v-if="feedbackError" class="text-[11px] font-medium text-red-600 px-1">
            {{ feedbackError }}
          </p>
        </form>

        <!-- Tombol Aksi -->
        <div class="space-y-2">
          <div class="flex gap-2">
            <a
              :href="currentPhoto.image_url || currentPhoto.url"
              target="_blank"
              download
              class="flex flex-1 items-center justify-center gap-1.5 rounded-2xl border border-[#EAE7E1] bg-white py-3 text-xs font-semibold text-[#2C3E35] transition hover:bg-[#E8ECE9] shadow-xs"
            >
              <svg class="h-4 w-4 text-[#8A9992]" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4" />
              </svg>
              Download
            </a>

            <button
              @click="emit('close')"
              type="button"
              class="flex flex-1 items-center justify-center gap-1.5 rounded-2xl bg-[#2C3E35] py-3 text-xs font-bold text-white transition hover:bg-[#202e27] shadow-sm"
            >
              View Details
            </button>
          </div>

          <button
            @click="emit('delete', currentPhoto.id)"
            type="button"
            class="w-full flex items-center justify-center gap-1.5 rounded-2xl border border-[#FEEAE6] bg-[#FEEAE6]/50 py-2.5 text-xs font-bold text-[#D96B5B] transition hover:bg-[#FEEAE6]"
          >
            <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16" />
            </svg>
            Hapus Foto Ini
          </button>
        </div>
      </div>
    </div>
  </div>
</template>