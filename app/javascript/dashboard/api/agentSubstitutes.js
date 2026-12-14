import ApiClient from './ApiClient';

class AgentSubstitutes extends ApiClient {
  constructor() {
    super('agent_substitutes', { accountScoped: true });
  }
}

export default new AgentSubstitutes();
