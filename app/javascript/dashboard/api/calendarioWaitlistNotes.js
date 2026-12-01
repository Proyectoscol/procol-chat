import ApiClient from './ApiClient';

class CalendarioWaitlistNotesAPI extends ApiClient {
  constructor() {
    super('calendario/waitlist_notes', { accountScoped: true });
  }
}

export default new CalendarioWaitlistNotesAPI();
