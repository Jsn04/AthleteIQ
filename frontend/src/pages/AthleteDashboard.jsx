import React from 'react';
import { Navigate } from 'react-router-dom';
import Home from '../components/athlete/Home';
import { isGymAcademy } from '../homeRoutes';

export default function AthleteDashboard() {
    return isGymAcademy() ? <Navigate to="/gym-member-dashboard" replace /> : <Home />;
}
