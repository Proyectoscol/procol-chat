import CalendarioWaitlistConfirmationSettingAPI from '../../api/calendarioWaitlistConfirmationSetting';

export const state = {
  record: {},
  uiFlags: {
    isFetching: false,
    isUpdating: false,
  },
};

export const getters = {
  getSetting(_state) {
    return _state.record;
  },
  getUIFlags(_state) {
    return _state.uiFlags;
  },
};

export const actions = {
  get: async ({ commit }) => {
    commit('setUIFlags', { isFetching: true });
    try {
      const response = await CalendarioWaitlistConfirmationSettingAPI.get();
      commit('setSetting', response.data);
    } finally {
      commit('setUIFlags', { isFetching: false });
    }
  },

  update: async ({ commit }, data) => {
    commit('setUIFlags', { isUpdating: true });
    try {
      const response = await CalendarioWaitlistConfirmationSettingAPI.update({
        waitlist_confirmation_setting: data,
      });
      commit('setSetting', response.data);
      return response.data;
    } finally {
      commit('setUIFlags', { isUpdating: false });
    }
  },
};

export const mutations = {
  setUIFlags(_state, data) {
    _state.uiFlags = { ..._state.uiFlags, ...data };
  },
  setSetting(_state, record) {
    _state.record = record;
  },
};

export default {
  namespaced: true,
  state,
  getters,
  actions,
  mutations,
};
