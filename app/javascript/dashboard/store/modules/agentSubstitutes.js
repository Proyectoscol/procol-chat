import * as MutationHelpers from 'shared/helpers/vuex/mutationHelpers';
import types from '../mutation-types';
import AgentSubstitutesAPI from '../../api/agentSubstitutes';
import { throwErrorMessage } from '../utils/api';
import camelcaseKeys from 'camelcase-keys';
import snakecaseKeys from 'snakecase-keys';

export const state = {
  records: [],
  uiFlags: {
    isFetching: false,
    isCreating: false,
    isUpdating: false,
    isDeleting: false,
  },
};

export const getters = {
  getAgentSubstitutes(_state) {
    return _state.records;
  },
  getUIFlags(_state) {
    return _state.uiFlags;
  },
};

export const actions = {
  get: async function get({ commit }) {
    commit(types.SET_AGENT_SUBSTITUTES_UI_FLAG, { isFetching: true });
    try {
      const response = await AgentSubstitutesAPI.get();
      commit(
        types.SET_AGENT_SUBSTITUTES,
        camelcaseKeys(response.data, { deep: true })
      );
    } catch (error) {
      throwErrorMessage(error);
    } finally {
      commit(types.SET_AGENT_SUBSTITUTES_UI_FLAG, { isFetching: false });
    }
  },

  create: async function create({ commit }, substituteObj) {
    commit(types.SET_AGENT_SUBSTITUTES_UI_FLAG, { isCreating: true });
    try {
      const response = await AgentSubstitutesAPI.create(
        snakecaseKeys(substituteObj)
      );
      commit(
        types.ADD_AGENT_SUBSTITUTE,
        camelcaseKeys(response.data, { deep: true })
      );
      return response.data;
    } catch (error) {
      throwErrorMessage(error);
      throw error;
    } finally {
      commit(types.SET_AGENT_SUBSTITUTES_UI_FLAG, { isCreating: false });
    }
  },

  update: async function update({ commit }, { id, ...substituteParams }) {
    commit(types.SET_AGENT_SUBSTITUTES_UI_FLAG, { isUpdating: true });
    try {
      const response = await AgentSubstitutesAPI.update(
        id,
        snakecaseKeys(substituteParams)
      );
      commit(
        types.EDIT_AGENT_SUBSTITUTE,
        camelcaseKeys(response.data, { deep: true })
      );
      return response.data;
    } catch (error) {
      throwErrorMessage(error);
      throw error;
    } finally {
      commit(types.SET_AGENT_SUBSTITUTES_UI_FLAG, { isUpdating: false });
    }
  },

  delete: async function deleteSubstitute({ commit }, substituteId) {
    commit(types.SET_AGENT_SUBSTITUTES_UI_FLAG, { isDeleting: true });
    try {
      await AgentSubstitutesAPI.delete(substituteId);
      commit(types.DELETE_AGENT_SUBSTITUTE, substituteId);
    } catch (error) {
      throwErrorMessage(error);
      throw error;
    } finally {
      commit(types.SET_AGENT_SUBSTITUTES_UI_FLAG, { isDeleting: false });
    }
  },
};

export const mutations = {
  [types.SET_AGENT_SUBSTITUTES_UI_FLAG](_state, data) {
    _state.uiFlags = {
      ..._state.uiFlags,
      ...data,
    };
  },

  [types.SET_AGENT_SUBSTITUTES]: MutationHelpers.set,
  [types.ADD_AGENT_SUBSTITUTE]: MutationHelpers.create,
  [types.EDIT_AGENT_SUBSTITUTE]: MutationHelpers.updateAttributes,
  [types.DELETE_AGENT_SUBSTITUTE]: MutationHelpers.destroy,
};

export default {
  namespaced: true,
  state,
  getters,
  actions,
  mutations,
};
