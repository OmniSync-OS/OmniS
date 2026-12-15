import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from './auth/AuthProvider';
import { ProductsPage } from './features/catalog/ProductsPage';
import { TenantsPage } from './features/tenants/TenantsPage';
import { AppLayout } from './layout/AppLayout';

export function App() {
  const { hasAnyRole } = useAuth();
  const home = hasAnyRole('PLATFORM_ADMIN') ? '/tenants' : '/products';
  return (
    <Routes>
      <Route element={<AppLayout />}>
        {hasAnyRole('PLATFORM_ADMIN') && <Route path="/tenants" element={<TenantsPage />} />}
        <Route path="/products" element={<ProductsPage />} />
        <Route path="*" element={<Navigate to={home} replace />} />
      </Route>
    </Routes>
  );
}
