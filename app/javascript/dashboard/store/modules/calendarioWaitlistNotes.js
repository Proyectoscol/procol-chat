import * as MutationHelpers from 'shared/helpers/vuex/mutationHelpers';
import CalendarioWaitlistNotesAPI from '../../api/calendarioWaitlistNotes';

export const state = {
  records: [],
  uiFlags: {
    isFetching: false,
    isCreating: false,
    isDeleting: false,
  },
};

export const getters = {
  getWaitlistNotes(_state) {
    return _state.records;
  },
  getUIFlags(_state) {
    return _state.uiFlags;
  },
};

export const actions = {
  get: async ({ commit }) => {
    commit('setUIFlags', { isFetching: true });
    try {
      const response = await CalendarioWaitlistNotesAPI.get();
      commit('setWaitlistNotes', response.data);
    } finally {
      commit('setUIFlags', { isFetching: false });
    }
  },

  create: async ({ commit }, data) => {
    commit('setUIFlags', { isCreating: true });
    try {
      const response = await CalendarioWaitlistNotesAPI.create({
        waitlist_note: data,
      });
      commit('addWaitlistNote', response.data);
      return response.data;
    } finally {
      commit('setUIFlags', { isCreating: false });
    }
  },

  delete: async ({ commit }, id) => {
    commit('setUIFlags', { isDeleting: true });
    try {
      await CalendarioWaitlistNotesAPI.delete(id);
      commit('deleteWaitlistNote', id);
    } finally {
      commit('setUIFlags', { isDeleting: false });
    }
  },
};

export const mutations = {
  setUIFlags(_state, data) {
    _state.uiFlags = { ..._state.uiFlags, ...data };
  },
  setWaitlistNotes: MutationHelpers.set,
  addWaitlistNote: MutationHelpers.create,
  deleteWaitlistNote: MutationHelpers.destroy,
};

export default {
  namespaced: true,
  state,
  getters,
  actions,
  mutations,
};
