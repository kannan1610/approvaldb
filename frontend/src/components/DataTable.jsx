import React, { useMemo, useState } from 'react';
import {
  flexRender,
  getCoreRowModel,
  getPaginationRowModel,
  getSortedRowModel,
  useReactTable
} from '@tanstack/react-table';
import { ArrowDown, ArrowUp, ArrowUpDown, ChevronLeft, ChevronRight } from 'lucide-react';

/**
 * Reusable responsive DataTable powered by @tanstack/react-table.
 * Supports client-side sorting and either server-side or client-side pagination.
 */
export default function DataTable({
  columns,
  data = [],
  loading = false,
  loadingMessage = 'Loading...',
  emptyMessage = 'No records found.',
  pagination = null,
  onPageChange = null,
  initialPageSize = 10,
  enableSorting = true,
  toolbar = null,
  getRowId
}) {
  const [sorting, setSorting] = useState([]);
  const isServerPaginated = Boolean(pagination && onPageChange);

  const table = useReactTable({
    data: useMemo(() => data || [], [data]),
    columns,
    state: {
      sorting
    },
    onSortingChange: setSorting,
    enableSorting,
    getRowId,
    getCoreRowModel: getCoreRowModel(),
    getSortedRowModel: getSortedRowModel(),
    ...(isServerPaginated
      ? {}
      : {
          getPaginationRowModel: getPaginationRowModel(),
          initialState: {
            pagination: {
              pageSize: initialPageSize
            }
          }
        })
  });

  const rows = table.getRowModel().rows;
  const colCount = columns.length;

  const currentPage = isServerPaginated
    ? pagination.page
    : table.getState().pagination.pageIndex + 1;
  const totalPages = isServerPaginated
    ? Math.max(pagination.totalPages, 1)
    : Math.max(table.getPageCount(), 1);
  const totalRecords = isServerPaginated ? pagination.totalRecords : data.length;

  const canPrev = isServerPaginated ? currentPage > 1 : table.getCanPreviousPage();
  const canNext = isServerPaginated ? currentPage < totalPages : table.getCanNextPage();

  const handlePrev = () => {
    if (isServerPaginated) {
      onPageChange(currentPage - 1);
    } else {
      table.previousPage();
    }
  };

  const handleNext = () => {
    if (isServerPaginated) {
      onPageChange(currentPage + 1);
    } else {
      table.nextPage();
    }
  };

  return (
    <div className="datatable-container">
      {toolbar}

      <div className="table-wrap">
        <table className="datatable">
          <thead>
            {table.getHeaderGroups().map((headerGroup) => (
              <tr key={headerGroup.id}>
                {headerGroup.headers.map((header) => {
                  const canSort = enableSorting && header.column.getCanSort();
                  const sorted = header.column.getIsSorted();
                  const alignRight = header.column.columnDef.meta?.align === 'right';

                  return (
                    <th
                      key={header.id}
                      style={alignRight ? { textAlign: 'right' } : undefined}
                      className={canSort ? 'sortable-th' : undefined}
                      onClick={canSort ? header.column.getToggleSortingHandler() : undefined}
                    >
                      <span
                        className="th-inner"
                        style={alignRight ? { justifyContent: 'flex-end' } : undefined}
                      >
                        {header.isPlaceholder
                          ? null
                          : flexRender(header.column.columnDef.header, header.getContext())}
                        {canSort && (
                          <span className="sort-icon" aria-hidden="true">
                            {sorted === 'asc' ? (
                              <ArrowUp size={13} />
                            ) : sorted === 'desc' ? (
                              <ArrowDown size={13} />
                            ) : (
                              <ArrowUpDown size={13} opacity={0.45} />
                            )}
                          </span>
                        )}
                      </span>
                    </th>
                  );
                })}
              </tr>
            ))}
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan={colCount} className="table-state-cell">
                  {loadingMessage}
                </td>
              </tr>
            ) : rows.length === 0 ? (
              <tr>
                <td colSpan={colCount} className="table-state-cell">
                  {emptyMessage}
                </td>
              </tr>
            ) : (
              rows.map((row) => (
                <tr key={row.id}>
                  {row.getVisibleCells().map((cell) => {
                    const alignRight = cell.column.columnDef.meta?.align === 'right';
                    return (
                      <td
                        key={cell.id}
                        style={alignRight ? { textAlign: 'right' } : undefined}
                      >
                        {flexRender(cell.column.columnDef.cell, cell.getContext())}
                      </td>
                    );
                  })}
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      {(isServerPaginated || totalRecords > initialPageSize) && (
        <div className="pagination">
          <span>
            Showing page {currentPage} of {totalPages} ({totalRecords} total)
          </span>
          <div className="pagination-actions">
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              disabled={!canPrev}
              onClick={handlePrev}
            >
              <ChevronLeft size={14} />
              <span>Previous</span>
            </button>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              disabled={!canNext}
              onClick={handleNext}
            >
              <span>Next</span>
              <ChevronRight size={14} />
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
