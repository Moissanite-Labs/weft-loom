"""Real chart of a complex exponential. Final feature dimension is interleaved xy."""
import numpy as np


def planes(x):
    return x.reshape(*x.shape[:-1], -1, 2)


def coefficients(t, beta, omega, two_way):
    t = np.asarray(t, dtype=np.float64)[..., None]
    d = abs(t) if two_way else t
    r = np.exp(-d * beta**2)
    return r * np.cos(t * omega), r * np.sin(t * omega)


def rotate(x, c, s):
    u, v = planes(x)[..., 0], planes(x)[..., 1]
    return np.stack((c*u - s*v, s*u + c*v), -1).reshape(x.shape)


def transport(x, t, beta, omega, two_way=False):
    """t has shape x.shape[:-1]. Signed by default, bounded two-way envelope on request."""
    return rotate(x, *coefficients(t, beta, omega, two_way))


def adjoint(x, t, beta, omega, grad, two_way=False):
    """Return gradients of the pairing with grad wrt x, t, beta, omega."""
    c, s = coefficients(t, beta, omega, two_way)
    dx = rotate(grad, c, -s)
    y, g = planes(rotate(x, c, s)), planes(grad)
    radial = (y*g).sum(-1)
    angular = y[..., 0]*g[..., 1] - y[..., 1]*g[..., 0]
    axes = tuple(range(t.ndim))
    z = t[..., None]
    d, sign = (abs(z), np.sign(z)) if two_way else (z, 1)
    dt = (omega*angular - beta**2 * sign * radial).sum(-1)
    return dx, dt, (-2*beta*d*radial).sum(axes), (z*angular).sum(axes)


def sphere(log_radius, angle):
    """Inverse stereographic chart in log-polar coordinates, stable at both poles."""
    q = np.exp(-np.abs(log_radius))
    r = 2*q/(1+q*q)
    return np.stack((r*np.cos(angle), r*np.sin(angle), np.tanh(log_radius)), -1)


def upper_half(z, height, t, beta, omega):
    """Upper half space H^3. z is a complex coordinate and height is positive."""
    if np.any(np.asarray(height) <= 0):
        raise ValueError("positive height required")
    scale = np.exp(-beta**2*t)
    return z*scale*np.exp(1j*omega*t), height*scale

