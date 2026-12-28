<script setup>
import { computed, useAttrs } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';

const attrs = useAttrs();
const globalConfig = useMapGetter('globalConfig/get');

// Este logo vive en huecos cuadrados del sidebar (16 y 28 px), así que su
// variante oscura es el thumbnail oscuro, no LOGO_DARK: ese es el apaisado
// de ~4.4:1 del login y aquí saldría deformado.
//
// Si no se ha subido uno oscuro se reusa el claro, para no dejar el hueco
// vacío. Puede no leerse sobre fondo oscuro, y eso lo resuelve el
// administrador subiéndolo desde Super Admin.
const darkThumbnail = computed(
  () => globalConfig.value.logoThumbnailDark || globalConfig.value.logoThumbnail
);
</script>

<template>
  <template v-if="globalConfig.logoThumbnail">
    <img
      v-bind="attrs"
      :src="globalConfig.logoThumbnail"
      :alt="globalConfig.installationName"
      class="dark:hidden"
    />
    <img
      v-bind="attrs"
      :src="darkThumbnail"
      :alt="globalConfig.installationName"
      class="hidden dark:block"
    />
  </template>
  <svg
    v-else
    v-once
    v-bind="attrs"
    width="16"
    height="16"
    viewBox="0 0 16 16"
    fill="none"
    xmlns="http://www.w3.org/2000/svg"
  >
    <g clip-path="url(#woot-logo-clip-2342424e23u32098)">
      <path
        d="M8 16C12.4183 16 16 12.4183 16 8C16 3.58172 12.4183 0 8 0C3.58172 0 0 3.58172 0 8C0 12.4183 3.58172 16 8 16Z"
        fill="#2781F6"
      />
      <path
        d="M11.4172 11.4172H7.70831C5.66383 11.4172 4 9.75328 4 7.70828C4 5.66394 5.66383 4 7.70835 4C9.75339 4 11.4172 5.66394 11.4172 7.70828V11.4172Z"
        fill="white"
        stroke="white"
        stroke-width="0.1875"
      />
    </g>
    <defs>
      <clipPath id="woot-logo-clip-2342424e23u32098">
        <rect width="16" height="16" fill="white" />
      </clipPath>
    </defs>
  </svg>
</template>
