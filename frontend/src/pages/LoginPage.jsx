import React, { useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  ShieldCheck,
  LogIn,
  AlertCircle,
  CheckCircle2,
  RefreshCw,
  Check,
  TrafficCone,
  Bike,
  Bus,
  Trees,
  Home,
  Cloud,
  Car
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { notifyError, notifySuccess } from '../utils/toast';

const CAPTCHA_CHALLENGES = [
  {
    id: 'traffic-cones',
    prompt: 'Traffic Cones',
    tiles: [
      { id: 0, kind: 'cone', isTarget: true, bg: '#fef3c7', color: '#ea580c' },
      { id: 1, kind: 'tree', isTarget: false, bg: '#dcfce7', color: '#15803d' },
      { id: 2, kind: 'cone', isTarget: true, bg: '#ffedd5', color: '#c2410c' },
      { id: 3, kind: 'home', isTarget: false, bg: '#e0e7ff', color: '#4338ca' },
      { id: 4, kind: 'car', isTarget: false, bg: '#f1f5f9', color: '#334155' },
      { id: 5, kind: 'cone', isTarget: true, bg: '#fef9c3', color: '#d97706' },
      { id: 6, kind: 'cloud', isTarget: false, bg: '#e0f2fe', color: '#0284c7' },
      { id: 7, kind: 'bike', isTarget: false, bg: '#fae8ff', color: '#a21caf' },
      { id: 8, kind: 'tree', isTarget: false, bg: '#ecfccb', color: '#4d7c0f' }
    ]
  },
  {
    id: 'bicycles',
    prompt: 'Bicycles',
    tiles: [
      { id: 0, kind: 'cloud', isTarget: false, bg: '#e0f2fe', color: '#0284c7' },
      { id: 1, kind: 'bike', isTarget: true, bg: '#dbeafe', color: '#1d4ed8' },
      { id: 2, kind: 'bus', isTarget: false, bg: '#fef3c7', color: '#b45309' },
      { id: 3, kind: 'bike', isTarget: true, bg: '#ede9fe', color: '#6d28d9' },
      { id: 4, kind: 'home', isTarget: false, bg: '#f1f5f9', color: '#475569' },
      { id: 5, kind: 'tree', isTarget: false, bg: '#dcfce7', color: '#15803d' },
      { id: 6, kind: 'car', isTarget: false, bg: '#fee2e2', color: '#b91c1c' },
      { id: 7, kind: 'bike', isTarget: true, bg: '#cffafe', color: '#0e7490' },
      { id: 8, kind: 'cone', isTarget: false, bg: '#ffedd5', color: '#c2410c' }
    ]
  },
  {
    id: 'buses',
    prompt: 'Buses',
    tiles: [
      { id: 0, kind: 'bus', isTarget: true, bg: '#fef3c7', color: '#b45309' },
      { id: 1, kind: 'car', isTarget: false, bg: '#f1f5f9', color: '#334155' },
      { id: 2, kind: 'home', isTarget: false, bg: '#e0e7ff', color: '#4338ca' },
      { id: 3, kind: 'tree', isTarget: false, bg: '#dcfce7', color: '#15803d' },
      { id: 4, kind: 'bus', isTarget: true, bg: '#dbeafe', color: '#1d4ed8' },
      { id: 5, kind: 'cloud', isTarget: false, bg: '#e0f2fe', color: '#0284c7' },
      { id: 6, kind: 'bike', isTarget: false, bg: '#fae8ff', color: '#a21caf' },
      { id: 7, kind: 'cone', isTarget: false, bg: '#ffedd5', color: '#c2410c' },
      { id: 8, kind: 'bus', isTarget: true, bg: '#fee2e2', color: '#b91c1c' }
    ]
  }
];

function renderTileIcon(kind, color) {
  const props = { size: 28, color, strokeWidth: 2 };
  switch (kind) {
    case 'cone':
      return <TrafficCone {...props} />;
    case 'bike':
      return <Bike {...props} />;
    case 'bus':
      return <Bus {...props} />;
    case 'tree':
      return <Trees {...props} />;
    case 'home':
      return <Home {...props} />;
    case 'cloud':
      return <Cloud {...props} />;
    case 'car':
    default:
      return <Car {...props} />;
  }
}

export default function LoginPage() {
  const { login } = useAuth();
  const navigate = useNavigate();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [robotVerified, setRobotVerified] = useState(false);
  const [showChallenge, setShowChallenge] = useState(false);
  const [challengeIdx, setChallengeIdx] = useState(0);
  const [selectedTiles, setSelectedTiles] = useState([]);
  const [captchaError, setCaptchaError] = useState('');
  const [error, setError] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const activeChallenge = useMemo(
    () => CAPTCHA_CHALLENGES[challengeIdx % CAPTCHA_CHALLENGES.length],
    [challengeIdx]
  );

  const handleRobotCheckboxChange = (checked) => {
    setCaptchaError('');
    if (!checked) {
      setRobotVerified(false);
      setShowChallenge(false);
      setSelectedTiles([]);
      return;
    }
    if (!robotVerified) {
      setSelectedTiles([]);
      setShowChallenge(true);
    }
  };

  const toggleTile = (tileId) => {
    setCaptchaError('');
    setSelectedTiles((prev) =>
      prev.includes(tileId) ? prev.filter((id) => id !== tileId) : [...prev, tileId]
    );
  };

  const handleRefreshChallenge = () => {
    setCaptchaError('');
    setSelectedTiles([]);
    setChallengeIdx((prev) => (prev + 1) % CAPTCHA_CHALLENGES.length);
  };

  const handleVerifyChallenge = () => {
    const expectedIds = activeChallenge.tiles
      .filter((t) => t.isTarget)
      .map((t) => t.id)
      .sort((a, b) => a - b);
    const chosenIds = [...selectedTiles].sort((a, b) => a - b);

    const isMatch =
      expectedIds.length === chosenIds.length &&
      expectedIds.every((id, idx) => id === chosenIds[idx]);

    if (!isMatch) {
      setCaptchaError('Please select all matching images and try again.');
      setSelectedTiles([]);
      setChallengeIdx((prev) => (prev + 1) % CAPTCHA_CHALLENGES.length);
      return;
    }

    setCaptchaError('');
    setRobotVerified(true);
    setShowChallenge(false);
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');

    if (!robotVerified) {
      const msg = 'Please complete the "I\'m not a robot" image verification';
      setError(msg);
      notifyError(msg);
      return;
    }

    setSubmitting(true);

    try {
      await login(email, password);
      notifySuccess('Signed in successfully');
      navigate('/', { replace: true });
    } catch (err) {
      const msg = err.message || 'Unable to sign in';
      setError(msg);
      notifyError(msg);
      setRobotVerified(false);
      setShowChallenge(false);
      setSelectedTiles([]);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="auth-wrapper">
      <div className="auth-card">
        <div className="auth-brand">
          <div className="auth-brand-icon">
            <ShieldCheck size={24} />
          </div>
          <div>
            <div className="auth-title">FlowApprove</div>
            <div className="auth-subtitle">Workflow Approval Management</div>
          </div>
        </div>

        {error && (
          <div className="alert alert-error">
            <AlertCircle size={18} style={{ flexShrink: 0, marginTop: 1 }} />
            <span>{error}</span>
          </div>
        )}

        <form onSubmit={handleSubmit}>
          <div className="form-group">
            <label className="form-label" htmlFor="email">
              Email Address
            </label>
            <input
              id="email"
              type="email"
              className="form-control"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="name@company.com"
              required
              autoFocus
            />
          </div>

          <div className="form-group">
            <label className="form-label" htmlFor="password">
              Password
            </label>
            <input
              id="password"
              type="password"
              className="form-control"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="Enter password"
              required
            />
          </div>

          <div className="form-group">
            <label
              htmlFor="robotCheck"
              data-testid="robot-captcha"
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 12,
                padding: '12px 14px',
                borderRadius: 8,
                border: `1px solid ${robotVerified ? 'var(--success)' : 'var(--border)'}`,
                background: robotVerified ? 'var(--success-soft)' : 'var(--surface-muted)',
                cursor: 'pointer',
                userSelect: 'none'
              }}
            >
              <span style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                <input
                  id="robotCheck"
                  type="checkbox"
                  checked={robotVerified}
                  onChange={(e) => handleRobotCheckboxChange(e.target.checked)}
                  style={{ width: 18, height: 18, cursor: 'pointer', accentColor: 'var(--primary)' }}
                />
                <span style={{ fontWeight: 600, fontSize: '0.9rem', color: 'var(--text)' }}>
                  I&apos;m not a robot
                </span>
              </span>
              <span style={{ display: 'flex', alignItems: 'center', gap: 4, fontSize: '0.72rem', color: 'var(--text-muted)' }}>
                {robotVerified ? (
                  <CheckCircle2 size={18} color="var(--success)" />
                ) : (
                  <ShieldCheck size={18} color="var(--text-muted)" />
                )}
                <span>reCAPTCHA</span>
              </span>
            </label>

            {showChallenge && !robotVerified && (
              <div
                data-testid="captcha-challenge"
                style={{
                  marginTop: 10,
                  border: '1px solid var(--border)',
                  borderRadius: 10,
                  overflow: 'hidden',
                  background: 'var(--surface)',
                  boxShadow: 'var(--shadow-md)'
                }}
              >
                <div
                  style={{
                    background: 'var(--primary)',
                    color: '#fff',
                    padding: '10px 14px'
                  }}
                >
                  <div style={{ fontSize: '0.75rem', opacity: 0.9 }}>Select all images with</div>
                  <div style={{ fontSize: '1.05rem', fontWeight: 700 }}>{activeChallenge.prompt}</div>
                </div>

                <div
                  style={{
                    display: 'grid',
                    gridTemplateColumns: 'repeat(3, 1fr)',
                    gap: 6,
                    padding: 10
                  }}
                >
                  {activeChallenge.tiles.map((tile) => {
                    const isSelected = selectedTiles.includes(tile.id);
                    return (
                      <button
                        key={tile.id}
                        type="button"
                        data-testid={`captcha-tile-${tile.id}`}
                        data-target={tile.isTarget ? 'true' : 'false'}
                        aria-pressed={isSelected}
                        onClick={() => toggleTile(tile.id)}
                        style={{
                          position: 'relative',
                          height: 68,
                          borderRadius: 8,
                          border: isSelected ? '2px solid var(--primary)' : '1px solid var(--border)',
                          background: tile.bg,
                          display: 'flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          cursor: 'pointer',
                          transform: isSelected ? 'scale(0.95)' : 'scale(1)',
                          transition: 'transform 0.12s, border-color 0.12s'
                        }}
                      >
                        {renderTileIcon(tile.kind, tile.color)}
                        {isSelected && (
                          <span
                            style={{
                              position: 'absolute',
                              top: 4,
                              right: 4,
                              width: 18,
                              height: 18,
                              borderRadius: '50%',
                              background: 'var(--primary)',
                              color: '#fff',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center'
                            }}
                          >
                            <Check size={12} />
                          </span>
                        )}
                      </button>
                    );
                  })}
                </div>

                {captchaError && (
                  <div style={{ padding: '0 10px 8px', fontSize: '0.8rem', color: 'var(--danger)', fontWeight: 500 }}>
                    {captchaError}
                  </div>
                )}

                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    padding: '8px 10px',
                    borderTop: '1px solid var(--border)',
                    background: 'var(--surface-muted)'
                  }}
                >
                  <button
                    type="button"
                    className="btn btn-secondary btn-sm"
                    onClick={handleRefreshChallenge}
                    aria-label="New challenge"
                    title="New challenge"
                  >
                    <RefreshCw size={14} />
                  </button>
                  <button
                    type="button"
                    className="btn btn-primary btn-sm"
                    onClick={handleVerifyChallenge}
                  >
                    Verify
                  </button>
                </div>
              </div>
            )}
          </div>

          <button type="submit" className="btn btn-primary" style={{ width: '100%' }} disabled={submitting}>
            <LogIn size={16} />
            <span>{submitting ? 'Signing in...' : 'Sign In'}</span>
          </button>
        </form>
      </div>
    </div>
  );
}
