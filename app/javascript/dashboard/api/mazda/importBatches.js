/* global axios */
import ApiClient from '../ApiClient';

class MazdaImportBatchesAPI extends ApiClient {
  constructor() {
    super('mazda/import_batches', { accountScoped: true });
  }

  // El tipo de archivo (pedidos/completitud) se detecta en el backend por
  // las columnas que trae, no lo elige el usuario.
  upload(file) {
    const formData = new FormData();
    formData.append('file', file);
    return axios.post(this.url, formData);
  }
}

export default new MazdaImportBatchesAPI();
