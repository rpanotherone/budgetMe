import { Edit } from "@mui/icons-material";
import {
    IconButton,
    Paper,
    Table,
    TableBody,
    TableCell,
    TableContainer,
    TableHead,
    TableRow,
} from "@mui/material";
import React from "react";

type TableViewProps = {
  data: any[];
  columns: { key: string; label: string }[];
  onEdit?: (id: string) => void;
  getCategoryDetails?: (id: string) => { name: string; icon: React.ReactNode } | undefined;
};

export default function TableView({ data, columns, onEdit, getCategoryDetails }: TableViewProps) {
  return (
    <TableContainer component={Paper} sx={{ marginTop: 2 }}>
      <Table>
        {/* Table Head */}
        <TableHead>
          <TableRow>
            {columns.map((col) => (
              <TableCell key={col.key} align="left" sx={{ fontWeight: "bold" }}>
                {col.label}
              </TableCell>
            ))}
            <TableCell align="left" sx={{ fontWeight: "bold" }}>
              Edit
            </TableCell>
          </TableRow>
        </TableHead>

        {/* Table Body */}
        <TableBody>
          {data.map((item) => (
            <TableRow key={item.id}>
              {columns.map((col) => {
                if (col.key === "category" && getCategoryDetails) {
                  const category = getCategoryDetails(item[col.key]);
                  return (
                    <TableCell key={col.key} align="left">
                      {category ? (
                        <>
                          {category.icon} {category.name}
                        </>
                      ) : (
                        "—"
                      )}
                    </TableCell>
                  );
                }
                if (col.key === "createdOn") {
                  const d = new Date(item[col.key]);
                  return (
                    <TableCell key={col.key} align="left">
                      {d.toLocaleDateString()} {d.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}
                    </TableCell>
                  );
                }
                return (
                  <TableCell key={col.key} align="left">
                    {item[col.key]}
                  </TableCell>
                );
              })}

              {/* Edit Button */}
              <TableCell align="left">
                {onEdit && (
                  <IconButton onClick={() => onEdit(item.id)}>
                    <Edit color="primary" />
                  </IconButton>
                )}
              </TableCell>
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </TableContainer>
  );
}
