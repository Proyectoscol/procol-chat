/* global axios */
import ApiClient from '../ApiClient';

class MazdaImportBatchesAPI extends ApiClient {
  constructor() {
    super('mazda/import_batches', { accountScoped: true });
  }

  upload(file, fileType) {
    const formData = new FormData();
    formData.append('file', file);
    formData.append('file_type', fileType);
    return axios.post(this.url, formData);
  }
}

export default new MazdaImportBatchesAPI();
