import toast from 'react-hot-toast';

export function notifySuccess(message) {
  return toast.success(message);
}

export function notifyError(message) {
  return toast.error(message);
}

export function notifyInfo(message) {
  return toast(message, {
    icon: 'ℹ️'
  });
}
