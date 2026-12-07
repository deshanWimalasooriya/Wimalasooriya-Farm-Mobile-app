import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AuthProvider } from './context/AuthContext';
import { ToastProvider } from './context/ToastContext';
import { RequireRole } from './components/RouteGuards';
import AdminLayout from './components/AdminLayout';
import PublicLandingPage from './pages/PublicLandingPage';
import AuthPage from './pages/AuthPage';
import CustomerPortalPage from './pages/CustomerPortalPage';
import ShareholderPortalPage from './pages/ShareholderPortalPage';
import AdminOverviewPage from './pages/admin/AdminOverviewPage';
import AdminFlockPage from './pages/admin/AdminFlockPage';
import AdminFinancePage from './pages/admin/AdminFinancePage';
import AdminOrdersPage from './pages/admin/AdminOrdersPage';
import AdminCustomersPage from './pages/admin/AdminCustomersPage';
import AdminFleetPage from './pages/admin/AdminFleetPage';
import AdminTeamPage from './pages/admin/AdminTeamPage';
import AdminShareholdersPage from './pages/admin/AdminShareholdersPage';
import AdminChatPage from './pages/admin/AdminChatPage';
import AdminInquiriesPage from './pages/admin/AdminInquiriesPage';
import AdminSettingsPage from './pages/admin/AdminSettingsPage';

export default function App() {
  return (
    <ToastProvider>
      <AuthProvider>
        <BrowserRouter>
          <Routes>
            <Route path="/" element={<PublicLandingPage />} />
            <Route path="/auth" element={<AuthPage />} />

            <Route
              path="/customer"
              element={
                <RequireRole allowed={['customer', 'admin']}>
                  <CustomerPortalPage />
                </RequireRole>
              }
            />

            <Route
              path="/shareholder"
              element={
                <RequireRole allowed={['shareholder', 'admin']}>
                  <ShareholderPortalPage />
                </RequireRole>
              }
            />

            <Route
              path="/admin"
              element={
                <RequireRole allowed={['admin']}>
                  <AdminLayout />
                </RequireRole>
              }
            >
              <Route index element={<AdminOverviewPage />} />
              <Route path="flock" element={<AdminFlockPage />} />
              <Route path="finance" element={<AdminFinancePage />} />
              <Route path="orders" element={<AdminOrdersPage />} />
              <Route path="customers" element={<AdminCustomersPage />} />
              <Route path="fleet" element={<AdminFleetPage />} />
              <Route path="team" element={<AdminTeamPage />} />
              <Route path="shareholders" element={<AdminShareholdersPage />} />
              <Route path="chat" element={<AdminChatPage />} />
              <Route path="inquiries" element={<AdminInquiriesPage />} />
              <Route path="settings" element={<AdminSettingsPage />} />
            </Route>

            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </BrowserRouter>
      </AuthProvider>
    </ToastProvider>
  );
}
