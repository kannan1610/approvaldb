import React, { useMemo } from 'react';
import Select from 'react-select';

/**
 * Responsive MultiSelect wrapper around react-select.
 * Accepts primitive values array (e.g. ['PENDING', 'APPROVED']) and returns primitive values array.
 */
export default function MultiSelect({
  options = [],
  value = [],
  onChange,
  placeholder = 'Select...',
  isDisabled = false,
  isClearable = true,
  className = '',
  ariaLabel
}) {
  const selectedOptions = useMemo(() => {
    const valSet = new Set(value || []);
    return options.filter((opt) => valSet.has(opt.value));
  }, [options, value]);

  const handleChange = (selected) => {
    const nextValues = (selected || []).map((opt) => opt.value);
    onChange?.(nextValues);
  };

  const customStyles = {
    control: (base, state) => ({
      ...base,
      minHeight: 38,
      borderRadius: 8,
      borderColor: state.isFocused ? 'var(--primary)' : 'var(--border)',
      boxShadow: state.isFocused ? '0 0 0 3px rgba(37, 99, 235, 0.12)' : 'none',
      backgroundColor: 'var(--surface)',
      fontSize: '0.875rem',
      '&:hover': {
        borderColor: state.isFocused ? 'var(--primary)' : '#cbd5e1'
      }
    }),
    multiValue: (base) => ({
      ...base,
      backgroundColor: 'var(--primary-soft)',
      borderRadius: 6
    }),
    multiValueLabel: (base) => ({
      ...base,
      color: 'var(--primary)',
      fontWeight: 600,
      fontSize: '0.78rem'
    }),
    multiValueRemove: (base) => ({
      ...base,
      color: 'var(--primary)',
      ':hover': {
        backgroundColor: '#dbeafe',
        color: 'var(--primary-hover)'
      }
    }),
    menu: (base) => ({
      ...base,
      zIndex: 60,
      borderRadius: 8,
      boxShadow: 'var(--shadow-md)',
      border: '1px solid var(--border)',
      fontSize: '0.875rem'
    }),
    option: (base, state) => ({
      ...base,
      backgroundColor: state.isSelected
        ? 'var(--primary)'
        : state.isFocused
        ? 'var(--primary-soft)'
        : 'transparent',
      color: state.isSelected ? '#fff' : 'var(--text)',
      cursor: 'pointer'
    }),
    placeholder: (base) => ({
      ...base,
      color: 'var(--text-muted)'
    })
  };

  return (
    <div className={`multiselect-wrap ${className}`.trim()}>
      <Select
        isMulti
        options={options}
        value={selectedOptions}
        onChange={handleChange}
        placeholder={placeholder}
        isDisabled={isDisabled}
        isClearable={isClearable}
        styles={customStyles}
        aria-label={ariaLabel || placeholder}
        classNamePrefix="rs"
      />
    </div>
  );
}
