-- CreateTable
CREATE TABLE "document_operations" (
    "id" UUID NOT NULL,
    "notebook_id" UUID NOT NULL,
    "op_id" TEXT NOT NULL,
    "actor_id" UUID NOT NULL,
    "sequence" INTEGER NOT NULL,
    "kind" TEXT NOT NULL,
    "page_id" TEXT,
    "payload" JSONB NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "document_operations_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "document_operations_notebook_id_sequence_idx" ON "document_operations"("notebook_id", "sequence");

-- CreateIndex
CREATE UNIQUE INDEX "document_operations_notebook_id_op_id_key" ON "document_operations"("notebook_id", "op_id");

-- CreateIndex
CREATE UNIQUE INDEX "document_operations_notebook_id_sequence_key" ON "document_operations"("notebook_id", "sequence");

-- AddForeignKey
ALTER TABLE "document_operations" ADD CONSTRAINT "document_operations_notebook_id_fkey" FOREIGN KEY ("notebook_id") REFERENCES "notebooks"("id") ON DELETE CASCADE ON UPDATE CASCADE;
