<template>
  <div class="p-6 bg-[#FAF7F2] min-h-screen">
    <div class="max-w-7xl mx-auto">
      <h1 class="text-2xl font-serif font-bold text-[#2C3E35] mb-6">User Photo Dumps Gallery</h1>

      <div v-if="photoDumps.length === 0" class="text-[#8A9992]">
        Belum ada foto yang diunggah oleh user.
      </div>

      <div class="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-6">
        <div
          v-for="dump in photoDumps"
          :key="dump.id"
          class="bg-white rounded-2xl shadow-xs border border-[#EAE7E1] overflow-hidden flex flex-col justify-between"
        >
          <div>
            <img :src="dump.image_url" alt="Photo Dump" class="w-full h-52 object-cover bg-gray-100" />

            <div class="p-4 space-y-2">
              <div>
                <p class="font-bold text-[#2C3E35] truncate">{{ dump.user_name }}</p>
                <p class="text-xs text-[#8A9992]">{{ dump.date }}</p>
              </div>

              <p
                v-if="dump.caption"
                class="text-xs text-[#2C3E35] bg-[#FAF7F2] border border-[#EAE7E1] rounded-xl px-3 py-2 leading-relaxed"
              >
                “{{ dump.caption }}”
              </p>
            </div>
          </div>

          <div class="px-4 pb-4 space-y-2.5">
            <!-- Form Komentar Admin ke Notif HP User -->
            <form @submit.prevent="sendComment(dump.id)" class="space-y-1">
              <div class="flex items-center gap-1.5">
                <input
                  v-model="comments[dump.id]"
                  type="text"
                  maxlength="200"
                  placeholder="Komentar ke notif HP..."
                  class="flex-1 min-w-0 px-3 py-2 bg-[#FAF7F2] border border-[#EAE7E1] rounded-xl text-xs text-[#2C3E35] placeholder-[#8A9992] focus:outline-none focus:ring-2 focus:ring-[#2C3E35]"
                />
                <button
                  type="submit"
                  :disabled="!(comments[dump.id] || '').trim() || sending[dump.id]"
                  class="px-3 py-2 rounded-xl bg-[#2C3E35] hover:bg-[#202e27] text-white text-xs font-bold transition disabled:opacity-40"
                >
                  {{ sending[dump.id] ? '...' : 'Kirim' }}
                </button>
              </div>
              <p v-if="statusSuccess[dump.id]" class="text-[11px] font-medium text-emerald-700">
                {{ statusSuccess[dump.id] }}
              </p>
              <p v-if="statusError[dump.id]" class="text-[11px] font-medium text-red-600">
                {{ statusError[dump.id] }}
              </p>
            </form>

            <a
              :href="`/admin/photo-dumps/${dump.id}/download`"
              class="block w-full text-center px-4 py-2 bg-[#E8ECE9] hover:bg-[#dce3de] text-[#2C3E35] text-xs font-semibold rounded-xl transition-colors"
            >
              Download Asli
            </a>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { reactive } from 'vue';
import { router } from '@inertiajs/vue3';

defineProps({
  photoDumps: {
    type: Array,
    required: true,
  },
});

const comments = reactive({});
const sending = reactive({});
const statusSuccess = reactive({});
const statusError = reactive({});

const sendComment = (dumpId) => {
  const trimmed = (comments[dumpId] || '').trim();
  if (!trimmed || sending[dumpId]) return;

  sending[dumpId] = true;
  statusSuccess[dumpId] = '';
  statusError[dumpId] = '';

  router.post(
    `/admin/photo-dumps/${dumpId}/comment`,
    { comment: trimmed },
    {
      preserveScroll: true,
      onSuccess: () => {
        comments[dumpId] = '';
        statusSuccess[dumpId] = 'Terkirim ke HP user ✓';
      },
      onError: (errors) => {
        statusError[dumpId] = errors.comment || 'Gagal mengirim notifikasi.';
      },
      onFinish: () => {
        sending[dumpId] = false;
      },
    }
  );
};
</script>