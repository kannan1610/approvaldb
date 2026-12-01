import Swal from 'sweetalert2';

const VARIANT_COLORS = {
  primary: '#2563eb',
  danger: '#dc2626',
  success: '#16a34a',
  warning: '#d97706'
};

/**
 * Show a themed SweetAlert2 confirmation dialog.
 * Returns true if confirmed, false otherwise.
 */
export async function confirmAction({
  title = 'Are you sure?',
  text = '',
  confirmText = 'Confirm',
  cancelText = 'Cancel',
  icon = 'warning',
  confirmVariant = 'danger'
} = {}) {
  const result = await Swal.fire({
    title,
    text,
    icon,
    showCancelButton: true,
    confirmButtonText: confirmText,
    cancelButtonText: cancelText,
    confirmButtonColor: VARIANT_COLORS[confirmVariant] || VARIANT_COLORS.primary,
    cancelButtonColor: '#64748b',
    reverseButtons: true,
    focusCancel: true,
    customClass: {
      popup: 'swal-responsive-popup'
    }
  });

  return result.isConfirmed;
}

/**
 * Show a themed SweetAlert2 success alert.
 */
export function showSwalSuccess(title, text = '') {
  return Swal.fire({
    title,
    text,
    icon: 'success',
    confirmButtonColor: VARIANT_COLORS.primary,
    customClass: {
      popup: 'swal-responsive-popup'
    }
  });
}

/**
 * Show a themed SweetAlert2 error alert.
 */
export function showSwalError(title, text = '') {
  return Swal.fire({
    title,
    text,
    icon: 'error',
    confirmButtonColor: VARIANT_COLORS.danger,
    customClass: {
      popup: 'swal-responsive-popup'
    }
  });
}
