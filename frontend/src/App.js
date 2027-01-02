import React from 'react';
import { BrowserRouter as Router, Routes, Route, Navigate } from 'react-router-dom';
import Login from './pages/Login';
import AcademyLogin from './pages/AcademyLogin';
import Dashboard from './pages/Dashboard';
import AthleteCheckIn from './pages/AthleteCheckIn';
import AthleteList from './pages/AthleteList';
import AthleteProfile from './pages/AthleteProfile';
import ParentView from './pages/ParentView';
import SportDashboard from './pages/SportDashboard';
import Family from './pages/Family';
import JoinProfile from './pages/JoinProfile';
import MyProfile from './pages/MyProfile';
import AthleteDashboard from './pages/AthleteDashboard';
import SessionPlannerPage from './pages/SessionPlannerPage';
import MeditationPage from './pages/MeditationPage';
import AcademyProfile from './pages/AcademyProfile';
import VitalsScan from './pages/VitalsScan';
import GymTrainerDashboard from './pages/GymTrainerDashboard';
import GymMemberDashboard from './pages/GymMemberDashboard';
import GymTrainingLog from './pages/GymTrainingLog';
import MessagesInbox from './pages/MessagesInbox';
import ScrollToTop from './components/motion/ScrollToTop';
import PageMotion from './components/motion/PageMotion';
import usePageSwitch from './components/motion/usePageSwitch';
import PacerDock from './components/pacer/PacerDock';
import { homeForRole } from './homeRoutes';
import { academyIn, outside, signedIn } from './passes';
import PageProblem from './components/common/PageProblem';
import UpgradeGate from './components/common/UpgradeGate';
import Terms from './pages/legal/Terms';
import Privacy from './pages/legal/Privacy';
import Refund from './pages/legal/Refund';
import Contact from './pages/legal/Contact';


const ProtectedRoute = ({ children, allowedRole }) => {
  const role = localStorage.getItem('role');
  if (!signedIn()) return <Navigate to={outside()} replace state={{ signIn: true }} />;
  // Signed in, but this page is for somebody else: their own first page.
  if (allowedRole && role !== allowedRole) return <Navigate to={homeForRole(role)} replace />;
  return children;
};

/** For anybody inside the academy. `door` is for before they have said who they are. */
const AcademyRoute = ({ children, door }) => (academyIn() || (!door && signedIn()) ? children : <Navigate to="/" replace state={{ signIn: true }} />);

function Pages() {
  const shown = usePageSwitch();
  return (
    <>
      <ScrollToTop pathname={shown.pathname} />
      <PageProblem where={shown.pathname}>
      <Routes location={shown}>
        <Route path="/" element={<AcademyLogin />} />

        <Route path="/terms" element={<Terms />} />
        <Route path="/privacy" element={<Privacy />} />
        <Route path="/refund" element={<Refund />} />
        <Route path="/contact" element={<Contact />} />

        <Route path="/family/:academyId" element={<Family />} />

        <Route path="/login" element={
          <AcademyRoute door><Login /></AcademyRoute>
        } />

        <Route path="/dashboard" element={
          <ProtectedRoute allowedRole="coach"><Dashboard /></ProtectedRoute>
        } />
        <Route path="/gym-dashboard" element={
          <ProtectedRoute allowedRole="coach"><GymTrainerDashboard /></ProtectedRoute>
        } />
        <Route path="/gym-member-dashboard" element={
          <ProtectedRoute allowedRole="athlete"><GymMemberDashboard /></ProtectedRoute>
        } />
        <Route path="/gym-training-log" element={
          <ProtectedRoute allowedRole="coach"><GymTrainingLog /></ProtectedRoute>
        } />
        <Route path="/athletes" element={
          <ProtectedRoute allowedRole="coach"><AthleteList /></ProtectedRoute>
        } />
        <Route path="/athlete/:name" element={
          <ProtectedRoute allowedRole="coach"><AthleteProfile /></ProtectedRoute>
        } />
        <Route path="/sport/:sport" element={
          <ProtectedRoute allowedRole="coach"><SportDashboard /></ProtectedRoute>
        } />
        <Route path="/session-planner" element={
          <ProtectedRoute allowedRole="coach"><SessionPlannerPage /></ProtectedRoute>
        } />
        <Route path="/messages" element={
          <ProtectedRoute allowedRole="coach"><MessagesInbox /></ProtectedRoute>
        } />

        <Route path="/join" element={
          <AcademyRoute door><JoinProfile /></AcademyRoute>
        } />
        <Route path="/my-profile" element={
          <ProtectedRoute allowedRole="athlete"><MyProfile /></ProtectedRoute>
        } />
        <Route path="/vitals" element={
          <ProtectedRoute allowedRole="athlete"><VitalsScan /></ProtectedRoute>
        } />
        <Route path="/checkin" element={
          <ProtectedRoute allowedRole="athlete"><AthleteCheckIn /></ProtectedRoute>
        } />
        <Route path="/athlete-dashboard" element={
          <ProtectedRoute allowedRole="athlete"><AthleteDashboard /></ProtectedRoute>
        } />

        <Route path="/parent" element={
          <ProtectedRoute allowedRole="parent"><ParentView /></ProtectedRoute>
        } />

        <Route path="/meditation" element={
          <AcademyRoute><MeditationPage /></AcademyRoute>
        } />
        <Route path="/academy-profile" element={
          <AcademyRoute><AcademyProfile /></AcademyRoute>
        } />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
      </PageProblem>
    </>
  );
}

function App() {
  return (
    <Router>
      <PageMotion />
      <UpgradeGate />
      <Pages />
      <PacerDock />
    </Router>
  );
}

export default App;