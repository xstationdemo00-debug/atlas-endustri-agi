const productionApi = 'https://atlas-endustri-agi-independent.onrender.com';

export const ATLAS_API_BASE = (import.meta.env?.VITE_ATLAS_API_BASE ?? productionApi).replace(/\/+$/, '');
